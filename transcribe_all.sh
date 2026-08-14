#!/usr/bin/env bash
set -euo pipefail

# Directories
VIDEO_DIR="${VIDEO_DIR:-/data}"
AUDIO_DIR="${AUDIO_DIR:-/data/audio}"
OUTPUT_DIR="${OUTPUT_DIR:-/data/transcripts}"

# WhisperX
MODEL="${MODEL:-large-v3}"
LANGUAGE="${LANGUAGE:-fr}"
DEVICE="${DEVICE:-cuda}"
COMPUTE_TYPE="${COMPUTE_TYPE:-float16}"
BATCH_SIZE="${BATCH_SIZE:-16}"
OUTPUT_FORMAT="${OUTPUT_FORMAT:-all}"
FORCE_TRANSCRIBE="${FORCE_TRANSCRIBE:-0}"

# Audio extraction
FORCE_EXTRACT="${FORCE_EXTRACT:-0}"

mkdir -p "$AUDIO_DIR"
mkdir -p "$OUTPUT_DIR"

echo "=== WhisperX video/audio batch pipeline ==="
echo "Video dir     : $VIDEO_DIR"
echo "Audio dir     : $AUDIO_DIR"
echo "Output dir    : $OUTPUT_DIR"
echo "Model         : $MODEL"
echo "Language      : $LANGUAGE"
echo "Device        : $DEVICE"
echo "Compute type  : $COMPUTE_TYPE"
echo "Batch size    : $BATCH_SIZE"
echo "Output format : $OUTPUT_FORMAT"
echo "Force extract : $FORCE_EXTRACT"
echo "Force transcribe : $FORCE_TRANSCRIBE"
echo

echo "=== Step 1: extracting audio from videos ==="

video_found=0

while IFS= read -r -d '' video_file; do
    video_found=1

    filename="$(basename "$video_file")"
    basename_no_ext="${filename%.*}"
    audio_file="$AUDIO_DIR/${basename_no_ext}.wav"

    echo
    echo "Video: $video_file"
    echo "Audio: $audio_file"

    if [ -f "$audio_file" ] && [ "$FORCE_EXTRACT" != "1" ]; then
        echo "Audio already exists, skipping extraction."
        continue
    fi

    ffmpeg -nostdin -y \
        -i "$video_file" \
        -vn \
        -ar 16000 \
        -ac 1 \
        -c:a pcm_s16le \
        "$audio_file"

done < <(find "$VIDEO_DIR" -maxdepth 1 -type f \( \
    -iname "*.mkv" -o \
    -iname "*.mp4" -o \
    -iname "*.mov" -o \
    -iname "*.avi" -o \
    -iname "*.webm" \
\) -print0)

if [ "$video_found" -eq 0 ]; then
    echo "No videos found in $VIDEO_DIR"
fi

echo
echo "=== Step 2: transcribing audio files with WhisperX ==="

audio_found=0

while IFS= read -r -d '' audio_file; do
    audio_found=1

    echo
    echo "----------------------------------------"
    echo "Transcribing: $audio_file"
    echo "----------------------------------------"

    base_name="$(basename "$audio_file" .wav)"

    if [ -f "$OUTPUT_DIR/${base_name}.txt" ] && [ "${FORCE_TRANSCRIBE:-0}" != "1" ]; then
        echo "Transcript already exists for $base_name, skipping."
        continue
    fi

    whisperx "$audio_file" \
        --model "$MODEL" \
        --language "$LANGUAGE" \
        --device "$DEVICE" \
        --compute_type "$COMPUTE_TYPE" \
        --batch_size "$BATCH_SIZE" \
        --output_dir "$OUTPUT_DIR" \
        --output_format "$OUTPUT_FORMAT"

done < <(find "$AUDIO_DIR" -maxdepth 1 -type f -iname "*.wav" -print0)

if [ "$audio_found" -eq 0 ]; then
    echo "No .wav files found in $AUDIO_DIR"
    exit 1
fi

echo
echo "Done."
echo "Extracted audio files: $AUDIO_DIR"
echo "Transcripts          : $OUTPUT_DIR"