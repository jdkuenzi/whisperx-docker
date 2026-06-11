# WhisperX GPU Docker

This project provides a Docker image that automatically runs **WhisperX** on videos, with NVIDIA GPU support via CUDA.

The pipeline automatically performs the following steps:

1. reads the videos available in the mounted folder;
2. extracts the audio with FFmpeg in `.wav` format, mono, 16 kHz;
3. stores the extracted audio files in an `audio` folder;
4. transcribes the `.wav` files with WhisperX;
5. stores the transcripts in a `transcripts` folder.

The image installs, among other things:

* Python / PyTorch with CUDA
* WhisperX
* FFmpeg
* the dependencies required for audio processing
* a script that automates audio extraction and transcription

---

## Project structure

```text
whisperX-docker/
├── Dockerfile
├── transcribe_all.sh
└── README.md
```

---

```mermaid
---
references:
  - "File: /transcribe_all.sh"
  - "File: /Dockerfile"
generationTime: 2026-06-10T15:48:02.704Z
---
flowchart TD
    START(["START"]) --> INIT["Initialize environment variables:<br/>VIDEO_DIR, AUDIO_DIR, OUTPUT_DIR<br/>MODEL, LANGUAGE, DEVICE, etc."]

    INIT --> MKDIR["Create directories:<br/>AUDIO_DIR, OUTPUT_DIR"]

    MKDIR --> DISPLAY["Display configuration<br/>parameters"]

    DISPLAY --> STAGE1["STAGE 1: Audio extraction from videos"]

    STAGE1 --> FIND_VID{{"Find video files:<br/>mkv, mp4, mov, avi, webm"}}

    FIND_VID -->|Files found| VID_LOOP["Process each video file"]

    VID_LOOP --> GET_NAME["Extract filename<br/>and base name"]

    GET_NAME --> AUDIO_EXISTS{{"Audio file<br/>already exists?"}}

    AUDIO_EXISTS -->|Yes & FORCE_EXTRACT=0| SKIP_EXTRACT["Skip extraction"]

    AUDIO_EXISTS -->|No or FORCE_EXTRACT=1| FFMPEG["Run FFmpeg:<br/>Extract 16 kHz mono WAV<br/>PCM 16-bit LE"]

    FFMPEG --> VID_LOOP_CHECK{{"More videos<br/>to process?"}}

    SKIP_EXTRACT --> VID_LOOP_CHECK

    VID_LOOP_CHECK -->|Yes| VID_LOOP

    VID_LOOP_CHECK -->|No| SET_VID_FOUND["Set video_found = 1"]

    FIND_VID -->|No files found| NO_VID["Display: no videos found<br/>Set video_found = 0"]

    SET_VID_FOUND --> STAGE2["STAGE 2: WhisperX transcription"]

    NO_VID --> STAGE2

    STAGE2 --> FIND_AUDIO{{"Find audio files:<br/>*.wav in AUDIO_DIR"}}

    FIND_AUDIO -->|Files found| AUDIO_LOOP["Process each audio file"]

    AUDIO_LOOP --> AUDIO_BASENAME["Extract base filename"]

    AUDIO_BASENAME --> TRANS_EXISTS{{"Transcript file<br/>already exists?"}}

    TRANS_EXISTS -->|Yes & FORCE_TRANSCRIBE=0| SKIP_TRANS["Skip transcription"]

    TRANS_EXISTS -->|No or FORCE_TRANSCRIBE=1| WHISPERX["Run WhisperX:<br/>--model, --language, --device<br/>--compute_type, --batch_size<br/>--output_format"]

    WHISPERX --> AUDIO_LOOP_CHECK{{"More audio files<br/>to process?"}}

    SKIP_TRANS --> AUDIO_LOOP_CHECK

    AUDIO_LOOP_CHECK -->|Yes| AUDIO_LOOP

    AUDIO_LOOP_CHECK -->|No| SET_AUDIO_FOUND["Set audio_found = 1"]

    FIND_AUDIO -->|No files found| NO_AUDIO["Set audio_found = 0"]

    SET_AUDIO_FOUND --> CHECK_AUDIO{{"audio_found = 0?"}}

    NO_AUDIO --> CHECK_AUDIO

    CHECK_AUDIO -->|Yes| ERROR["Display error:<br/>No audio files found"]

    CHECK_AUDIO -->|No| SUCCESS["Display success:<br/>Show output directories"]

    ERROR --> FAIL["Exit with code 1"]

    SUCCESS --> COMPLETE(["END - Success"])

    FAIL --> FAIL_END(["END - Failure"])
```

## Requirements

Before running the project, you need:

* Docker installed
* a CUDA-compatible NVIDIA GPU
* NVIDIA drivers installed
* Docker configured to access the GPU

---

## Build the Docker image

From the project folder:

```bash
docker build -t whisperx-gpu:latest .
```

---

## Check GPU access

After building the project image, you can check that the container can see the NVIDIA GPU:

```bash
docker run --rm --gpus all --entrypoint nvidia-smi whisperx-gpu:latest
```

You can also check that PyTorch correctly detects CUDA:

```bash
docker run --rm --gpus all --entrypoint python whisperx-gpu:latest -c "import torch; print('Torch:', torch.__version__); print('CUDA available:', torch.cuda.is_available()); print('CUDA version:', torch.version.cuda); print('GPU count:', torch.cuda.device_count()); print('GPU name:', torch.cuda.get_device_name(0) if torch.cuda.is_available() else 'No CUDA device')"
```

Example of expected output:

```text
Torch: 2.8.0+cu128
CUDA available: True
CUDA version: 12.8
GPU count: 1
GPU name: NVIDIA GeForce RTX ...
```

If `CUDA available` is `False`, it means that the container starts correctly, but PyTorch cannot see the GPU. In that case, check:

* the NVIDIA driver installation;
* Docker Desktop / WSL2;
* the use of the `--gpus all` option.

---

## Usage

The container expects the folder containing the videos to be mounted in `/data`.

Example:

```bash
docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  whisperx-gpu:latest
```

The script will automatically:

1. Look for videos in:

```text
/data
```

2. By default, extract audio files to:

```text
/data/audio
```

3. By default, generate transcripts in:

```text
/data/transcripts
```

---

## Generated file organization

Example after execution:

```text
/data
├── video1.mkv
├── video2.mkv
├── audio/
│   ├── video1.wav
│   └── video2.wav
└── transcripts/
    ├── video1.txt
    ├── video1.srt
    ├── video1.vtt
    ├── video1.json
    ├── video2.txt
    └── ...
```

---

## Audio extraction

Audio extraction follows this logic:

```bash
ffmpeg -i "$f" -vn -ar 16000 -ac 1 -c:a pcm_s16le "${f%.mkv}.wav"
```

In the Docker script, `.wav` files are placed in a separate folder:

```text
/data/audio
```

The FFmpeg parameters used are:

```bash
-vn
-ar 16000
-ac 1
-c:a pcm_s16le
```

This means:

| Option           | Description                            |
| ---------------- | -------------------------------------- |
| `-vn`            | ignores the video track                |
| `-ar 16000`      | converts the audio to 16 kHz           |
| `-ac 1`          | converts the audio to mono             |
| `-c:a pcm_s16le` | encodes the audio as 16-bit PCM WAV    |

---

## Supported video formats

The script automatically searches for the following video files:

```text
.mkv
.mp4
.mov
.avi
.webm
```

Only files located directly in the mounted folder are processed. Subfolders are not scanned by default.

---

## Hugging Face cache

The following volume prevents models from being downloaded again on every run:

```bash
-v "path/to/hf-cache:/root/.cache/huggingface"
```

Without this volume, WhisperX will have to download the `large-v3` model more often, which can take time.

---

## Configurable options

Parameters can be changed with environment variables.

Example:

```bash
docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  -e MODEL=large-v3 \
  -e LANGUAGE=fr \
  -e DEVICE=cuda \
  -e COMPUTE_TYPE=float16 \
  -e BATCH_SIZE=16 \
  -e OUTPUT_FORMAT=all \
  whisperx-gpu:latest
```

Available variables:

| Variable           | Default value       | Description                                                  |
| ------------------ | ------------------: | ------------------------------------------------------------ |
| `VIDEO_DIR`        |             `/data` | Folder containing the videos                                 |
| `AUDIO_DIR`        |       `/data/audio` | Folder where extracted `.wav` files will be placed           |
| `OUTPUT_DIR`       | `/data/transcripts` | Output folder for transcripts                                |
| `MODEL`            |          `large-v3` | Whisper model used                                           |
| `LANGUAGE`         |                `fr` | Transcription language                                       |
| `DEVICE`           |              `cuda` | Device used: `cuda` or `cpu`                                 |
| `COMPUTE_TYPE`     |           `float16` | Compute type used                                            |
| `BATCH_SIZE`       |                `16` | Batch size                                                   |
| `OUTPUT_FORMAT`    |               `all` | WhisperX output format                                       |
| `FORCE_EXTRACT`    |                 `0` | Forces audio re-extraction if the `.wav` file already exists |
| `FORCE_TRANSCRIBE` |                 `0` | Forces re-transcription even if an output already exists     |

---

## Force audio re-extraction

By default, if a `.wav` file already exists in the `audio` folder, it is not regenerated.

To force audio re-extraction:

```bash
docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  -e FORCE_EXTRACT=1 \
  whisperx-gpu:latest
```

---

## Generated outputs

With `OUTPUT_FORMAT=all`, WhisperX can generate several output formats:

```text
.json
.srt
.tsv
.txt
.vtt
```

The files are placed in:

```text
/data/transcripts
```

which corresponds, on the host machine, to:

```text
path/to/videos/transcripts
```

---

## Complete example

```bash
docker build -t whisperx-gpu:latest .

docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  -e MODEL=large-v3 \
  -e LANGUAGE=fr \
  -e DEVICE=cuda \
  -e COMPUTE_TYPE=float16 \
  -e BATCH_SIZE=16 \
  -e OUTPUT_FORMAT=all \
  whisperx-gpu:latest
```

---

## Diarization

Diarization identifies the different speakers.

It usually requires:

* a Hugging Face token;
* acceptance of the terms of use for the pyannote models.

Example launch with a token:

```bash
docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  -e HF_TOKEN="hf_xxxxxxxxxxxxxxxxx" \
  whisperx-gpu:latest
```

The script must then be adapted to add the WhisperX options:

```bash
--diarize --hf_token "$HF_TOKEN"
```

---

## Main command to remember

```bash
docker run --rm --gpus all \
  -v "path/to/videos:/data" \
  -v "path/to/hf-cache:/root/.cache/huggingface" \
  whisperx-gpu:latest
```
