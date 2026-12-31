//! On-device recognition of one finished recording, for `DeviceTranscriptionPlugin.kt`.
//!
//! Nothing here opens a socket: the audio and the text stay in the app's process.

use std::path::Path;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::{Mutex, PoisonError};

use tinyasr::{Models, Transcription, Word, lid};

const RATE: u32 = 16_000;
const BEAM: usize = 4;
/// How sure language detection must be to leave the user's first language.
/// Wrong guesses on German FLEURS clips all stayed below 0.15.
const SWITCH_CONFIDENCE: f32 = 0.8;
/// How strongly vocabulary is preferred. At 2.5 "Buzz" replaces a misheard "Boots" and a spoken "Bass"
/// stays "Bass"; at 3.5 it no longer does.
const VOCABULARY_SCORE: f32 = 2.5;

/// Which model file recognizes which languages.
const PACKS: [(&str, &[&str]); 2] = [
    ("fr-de.tzf", &["de", "fr"]),
    ("en-es-it-pt.tzf", &["en", "es", "it", "pt"]),
];

static CANCELLED: AtomicBool = AtomicBool::new(false);
/// The most recently used recognizer, kept so the next dictation starts at once.
static LOADED: Mutex<Option<(&'static str, Models)>> = Mutex::new(None);

pub fn cancel() {
    CANCELLED.store(true, Ordering::SeqCst);
}

fn pack_for(lang: &str) -> Option<&'static str> {
    PACKS
        .iter()
        .find(|(_, langs)| langs.contains(&lang))
        .map(|(file, _)| *file)
}

/// The supported languages of `preferred`, in the user's order.
fn supported<'a>(preferred: &'a str) -> Vec<&'a str> {
    let mut found = Vec::new();
    for lang in preferred.split(',').map(str::trim) {
        if pack_for(lang).is_some() && !found.contains(&lang) {
            found.push(lang);
        }
    }
    found
}

fn choose<'a>(langs: &[&'a str], detected: Option<(String, f32)>) -> Option<&'a str> {
    let first = *langs.first()?;
    match detected {
        Some((lang, p)) if p >= SWITCH_CONFIDENCE => {
            Some(langs.iter().copied().find(|l| *l == lang).unwrap_or(first))
        }
        _ => Some(first),
    }
}

fn append(text: &mut String, words: &[Word]) {
    for word in words {
        if !text.is_empty() && !word.join && !text.ends_with('\n') && !word.text.starts_with('\n') {
            text.push(' ');
        }
        text.push_str(&word.text);
    }
}

/// Restores the spelling of vocabulary with inner capitals: the model writes "Collabhub".
fn respell(text: &str, vocabulary: &[&str]) -> String {
    let special: Vec<(String, &str)> = vocabulary
        .iter()
        .filter(|word| word.chars().skip(1).any(char::is_uppercase))
        .map(|word| (word.to_lowercase(), *word))
        .collect();
    let mut out = String::with_capacity(text.len());
    let mut rest = text;
    while !rest.is_empty() {
        let end = rest
            .find(|c: char| !c.is_alphanumeric())
            .unwrap_or(rest.len());
        let (word, tail) = rest.split_at(end);
        let lower = word.to_lowercase();
        out.push_str(
            special
                .iter()
                .find(|(key, _)| *key == lower)
                .map_or(word, |(_, spelled)| spelled),
        );
        let gap = tail.find(char::is_alphanumeric).unwrap_or(tail.len());
        out.push_str(&tail[..gap]);
        rest = &tail[gap..];
    }
    out
}

/// Text of a mono recording. `preferred`: the device's languages, comma-separated, most wanted first.
/// `vocabulary`: words to prefer, one per line.
pub fn transcribe(
    dir: &Path,
    preferred: &str,
    vocabulary: &str,
    pcm: &[f32],
    rate: u32,
) -> Result<String, String> {
    CANCELLED.store(false, Ordering::SeqCst);
    let langs = supported(preferred);
    let threads = use_big_cores();
    let resampled;
    let pcm = if rate == RATE {
        pcm
    } else {
        resampled = lid::resample(pcm, rate, RATE);
        &resampled
    };
    let vad = dir.join("silero_vad.onnx");
    let detected = if langs.len() > 1 {
        let mut model = lid::Model::from_file(dir.join("tinylid.bin"))?;
        model.set_vad(&std::fs::read(&vad).map_err(|e| e.to_string())?)?;
        model.set_threads(threads);
        model.detect(&pcm[..pcm.len().min(60 * RATE as usize)], &langs)
    } else {
        None
    };
    let lang = choose(&langs, detected).ok_or("unsupported language")?;
    let pack = pack_for(lang).ok_or("unsupported language")?;

    let mut slot = LOADED.lock().unwrap_or_else(PoisonError::into_inner);
    if slot.as_ref().is_none_or(|(name, _)| *name != pack) {
        // Drop the other pack first, so two never share memory.
        *slot = None;
        let mut models = Models::load_file(dir.join(pack), &vad)?;
        models.set_para_file(Some(&dir.join("tinypar.tpar")))?;
        models.set_threads(threads);
        *slot = Some((pack, models));
    }
    let (_, models) = slot.as_ref().ok_or("recognizer not loaded")?;
    let mut pieces = Transcription::new(models, lang, BEAM)?;
    let vocabulary: Vec<&str> = vocabulary
        .lines()
        .map(str::trim)
        .filter(|w| !w.is_empty())
        .collect();
    pieces.set_context_phrases(&vocabulary, VOCABULARY_SCORE);
    pieces.push(pcm);
    pieces.finish();
    let mut text = String::new();
    for piece in pieces {
        if CANCELLED.load(Ordering::SeqCst) {
            return Err("cancelled".into());
        }
        append(&mut text, &piece);
    }
    Ok(respell(text.trim(), &vocabulary))
}

/// Pins the calling thread to the phone's fastest cores and returns how many there are, as TinyASR
/// advises: a step waits for its slowest thread. Workers it starts inherit the affinity.
#[cfg(target_os = "android")]
fn use_big_cores() -> usize {
    let capacities: Vec<u32> = (0..libc::CPU_SETSIZE as usize)
        .map_while(|cpu| {
            let path = format!("/sys/devices/system/cpu/cpu{cpu}/cpu_capacity");
            std::fs::read_to_string(path).ok()?.trim().parse().ok()
        })
        .collect();
    let Some(max) = capacities.iter().copied().max().filter(|max| *max > 0) else {
        return 2;
    };
    // SAFETY: `set` is a plain bit set that zeroed memory initializes, and every index is below CPU_SETSIZE.
    unsafe {
        let mut set: libc::cpu_set_t = std::mem::zeroed();
        let mut big = 0;
        for (cpu, capacity) in capacities.iter().enumerate() {
            if capacity * 10 >= max * 9 {
                libc::CPU_SET(cpu, &mut set);
                big += 1;
            }
        }
        // Refused (a background cpuset): run where the system puts us.
        libc::sched_setaffinity(0, std::mem::size_of::<libc::cpu_set_t>(), &set);
        big.min(4)
    }
}

#[cfg(not(target_os = "android"))]
fn use_big_cores() -> usize {
    2
}

mod bridge {
    use std::panic::{AssertUnwindSafe, catch_unwind};
    use std::path::Path;

    use jni::JNIEnv;
    use jni::objects::{JClass, JFloatArray, JString};
    use jni::sys::{jint, jstring};

    fn run(
        env: &mut JNIEnv,
        dir: &JString,
        languages: &JString,
        vocabulary: &JString,
        pcm: &JFloatArray,
        rate: jint,
    ) -> Result<jstring, String> {
        let dir: String = env.get_string(dir).map_err(|e| e.to_string())?.into();
        let languages: String = env.get_string(languages).map_err(|e| e.to_string())?.into();
        let vocabulary: String = env
            .get_string(vocabulary)
            .map_err(|e| e.to_string())?
            .into();
        let len = env.get_array_length(pcm).map_err(|e| e.to_string())?;
        let mut samples = vec![0.0f32; usize::try_from(len).unwrap_or(0)];
        env.get_float_array_region(pcm, 0, &mut samples)
            .map_err(|e| e.to_string())?;
        let rate = u32::try_from(rate).map_err(|_| "invalid sample rate")?;
        let text = super::transcribe(Path::new(&dir), &languages, &vocabulary, &samples, rate)?;
        Ok(env.new_string(text).map_err(|e| e.to_string())?.into_raw())
    }

    #[unsafe(no_mangle)]
    pub extern "system" fn Java_xyz_block_buzz_mobile_TinyAsr_transcribe(
        mut env: JNIEnv,
        _class: JClass,
        dir: JString,
        languages: JString,
        vocabulary: JString,
        pcm: JFloatArray,
        rate: jint,
    ) -> jstring {
        let outcome = catch_unwind(AssertUnwindSafe(|| {
            run(&mut env, &dir, &languages, &vocabulary, &pcm, rate)
        }))
        .unwrap_or_else(|_| Err("recognizer failed".into()));
        outcome.unwrap_or_else(|message| {
            let _ = env.throw_new("java/lang/IllegalStateException", message);
            std::ptr::null_mut()
        })
    }

    #[unsafe(no_mangle)]
    pub extern "system" fn Java_xyz_block_buzz_mobile_TinyAsr_cancel(_env: JNIEnv, _class: JClass) {
        super::cancel();
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn word(text: &str, join: bool) -> Word {
        Word {
            text: text.into(),
            start: 0.0,
            end: 0.0,
            join,
        }
    }

    #[test]
    fn keeps_supported_languages_in_the_users_order() {
        assert_eq!(supported("pl,de, en,de"), ["de", "en"]);
        assert!(supported("pl").is_empty());
    }

    #[test]
    fn leaves_the_first_language_only_when_sure() {
        let langs = ["de", "en"];
        assert_eq!(choose(&langs, Some(("en".into(), 0.14))), Some("de"));
        assert_eq!(choose(&langs, Some(("en".into(), 0.95))), Some("en"));
        assert_eq!(choose(&langs, None), Some("de"));
        assert_eq!(choose(&[], None), None);
    }

    #[test]
    fn joins_words_and_keeps_paragraph_breaks() {
        let mut text = String::new();
        append(&mut text, &[word("Hallo", false), word("Welt.", false)]);
        append(&mut text, &[word("\n\n", true), word("Neu", false)]);
        assert_eq!(text, "Hallo Welt.\n\nNeu");
    }

    #[test]
    fn respells_only_words_with_inner_capitals() {
        let words = ["CollabHub", "Buzz", "TinyASR"];
        assert_eq!(
            respell("Schau in Collabhub, tinyasr läuft (buzz).", &words),
            "Schau in CollabHub, TinyASR läuft (buzz)."
        );
    }

    #[test]
    fn missing_models_are_an_error() {
        assert!(transcribe(Path::new("/nonexistent"), "de", "", &[0.0; 1600], RATE).is_err());
    }
}
