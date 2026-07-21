FROM alpine:latest

# Gerekli Linux paketini (curl) yükle
RUN apk add --no-cache curl

WORKDIR /app

# Betik dosyasını içeri kopyala
COPY init.sh .

# Linux üzerinde çalışabilmesi için dosyaya çalıştırma yetkisi ver
RUN chmod +x init.sh

# Konteyner başladığında betiği çalıştır
CMD ["./init.sh"]
