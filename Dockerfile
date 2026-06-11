FROM pytorch/pytorch:2.8.0-cuda12.8-cudnn9-runtime

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONUNBUFFERED=1
ENV PIP_NO_CACHE_DIR=1

# WhisperX / audio dependencies
RUN apt-get update && apt-get install -y --no-install-recommends \
    ffmpeg \
    git \
    bash \
    ca-certificates \
    && rm -rf /var/lib/apt/lists/*

# Install WhisperX + Hugging Face download acceleration
RUN pip install --upgrade pip setuptools wheel && \
    pip install whisperx hf_xet

WORKDIR /app

COPY transcribe_all.sh /app/transcribe_all.sh
RUN chmod +x /app/transcribe_all.sh

ENTRYPOINT ["/app/transcribe_all.sh"]