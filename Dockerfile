FROM python:3.10-slim

WORKDIR /app

# Gerekli kütüphaneleri yükle (OpenSearch ve Embedding işlemleri için)
RUN pip install --no-cache-dir opensearch-py requests

# Kodları konteyner içine kopyala
COPY app.py .

# Uygulamayı çalıştır ve konteyneri açık tut
CMD ["python", "app.py"]
