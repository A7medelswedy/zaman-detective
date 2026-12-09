# Zaman Detective AI service as a Hugging Face Space (Docker SDK, free CPU). No keys in the image:
# set GEMINI_API_KEYS (and optional others) as Space *secrets* in the Space settings.
FROM python:3.12-slim
RUN useradd -m -u 1000 user
USER user
ENV HOME=/home/user PATH=/home/user/.local/bin:$PATH PYTHONUNBUFFERED=1 \
    PRIMARY_PROVIDER=gemini PRIMARY_TIMEOUT=8 CORS_ORIGINS=* \
    GEMINI_MODELS=gemini-3.1-flash-lite,gemini-3.5-flash-lite,gemini-3-flash-preview
WORKDIR /home/user/app
COPY --chown=user backend/requirements.txt backend/requirements.txt
RUN pip install --no-cache-dir --user -r backend/requirements.txt
COPY --chown=user . .
RUN mkdir -p backend/logs backend/cache data/dialogues
WORKDIR /home/user/app/backend
EXPOSE 7860
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "7860"]
