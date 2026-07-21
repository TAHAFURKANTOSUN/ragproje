#!/bin/sh

# 1. OpenSearch sunucusunun ayağa kalkmasını bekle (Healthcheck)
echo "OpenSearch servisinin hazır olması bekleniyor..."
until curl -s -k -u "admin:Sifre123!_UzunVeGuclu" https://opensearch-node:9200/_cluster/health | grep -q '"status":"'; do
    sleep 3
done
echo "OpenSearch hazır! Komutlar çalıştırılıyor..."

# 2. HİBRİT ARAMA PIPELINE OLUŞTURMA (PUT)
echo -e "\n[1/5] Hibrit Pipeline Oluşturuluyor..."
curl -X PUT "https://opensearch-node:9200/_search/pipeline/hibrit_pipeline" \
     -k -u "admin:Sifre123!_UzunVeGuclu" \
     -H "Content-Type: application/json" \
     -d '{
       "description": "Skor normalizasyon pipeline",
       "phase_results_processors": [
         {"normalization": {"technique": "min_max"}},
         {"combination": {"technique": "arithmetic_mean", "parameters": {"weights": [0.5, 0.5]}}}
       ]
     }'

# 3. VEKTÖR İNDEKSİ OLUŞTURMA (PUT - FAISS Motoru)
echo -e "\n[2/5] Vektör İndeksi Oluşturuluyor..."
curl -X PUT "https://opensearch-node:9200/destek_indeksi" \
     -k -u "admin:Sifre123!_UzunVeGuclu" \
     -H "Content-Type: application/json" \
     -d '{
       "settings": {"index": {"knn": true}},
       "mappings": {
         "properties": {
           "icerik": {"type": "text"},
           "metin_vektoru": {
             "type": "knn_vector",
             "dimension": 3,
             "method": {"name": "hnsw", "space_type": "cosinesimil", "engine": "faiss"}
           }
         }
       }
     }'

# 4. VERİ ENDEKSLEME (POST - Doküman 1)
echo -e "\n[3/5] Doküman 1 Ekleme..."
curl -X POST "https://opensearch-node:9200/destek_indeksi/_doc/1" \
     -k -u "admin:Sifre123!_UzunVeGuclu" \
     -H "Content-Type: application/json" \
     -d '{"icerik": "Kablosuz kulaklığınızı eşleştirmek için kutunun arkasındaki düğmeye 5 saniye basılı tutun.", "metin_vektoru": [0.15, 0.85, 0.45]}'

# 5. VERİ ENDEKSLEME (POST - Doküman 2)
echo -e "\n[4/5] Doküman 2 Ekleme..."
curl -X POST "https://opensearch-node:9200/destek_indeksi/_doc/2" \
     -k -u "admin:Sifre123!_UzunVeGuclu" \
     -H "Content-Type: application/json" \
     -d '{"icerik": "Mavi ışık yanıp söndüğünde bluetooth bağlantısı kurulmaya hazırdır.", "metin_vektoru": [0.91, 0.12, 0.05]}'

# OpenSearch'ün verileri hafızadan diskte aramaya hazır hale getirmesi için 1 saniye bekle
sleep 1

# 6. HİBRİT ARAMA TESTİ (GET)
echo -e "\n[5/5] TEST: Hibrit Arama Yapılıyor..."
curl -X GET "https://opensearch-node:9200/destek_indeksi/_search?search_pipeline=hibrit_pipeline" \
     -k -u "admin:Sifre123!_UzunVeGuclu" \
     -H "Content-Type: application/json" \
     -d '{
       "query": {
         "hybrid": {
           "queries": [
             {"match": {"icerik": "mavi ışık"}},
             {"knn": {"metin_vektoru": {"vector": [0.20, 0.80, 0.40], "k": 1}}}
           ]
         }
       }
     }'

# Konteynerın hemen kapanmaması, logları inceleyebilmeniz için arka planda bekletme
tail -f /dev/null
