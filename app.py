import time
import requests
from opensearchpy import OpenSearch

# 1. OpenSearch Bağlantısı (Konteyner ayağa kalkana kadar döngüde bekler)
host = 'opensearch-node'
auth = ('admin', 'Sifre123!_UzunVeGuclu')

print("OpenSearch bağlantısı bekleniyor...")
while True:
    try:
        client = OpenSearch(
            hosts=[{'host': host, 'port': 9200}],
            http_auth=auth,
            use_ssl=True,
            verify_certs=False,
            ssl_show_warn=False
        )
        if client.ping():
            break
    except:
        time.sleep(3)

print("Bağlantı başarılı! Yapılandırmalar başlıyor...")

# 2. HİBRİT ARAMA İÇİN SKOR NORMALİZASYON PIPELINE'I OLUŞTURMA (Zorunlu Adım)
pipeline_url = f"https://{host}:9200/_search/pipeline/hibrit_pipeline"
pipeline_data = {
    "description": "Metin ve Vektör skorlarını 0-1 arasında normalize eder",
    "phase_results_processors": [
        {
            "normalization": {
                "technique": "min_max"
            }
        },
        {
            "combination": {
                "technique": "arithmetic_mean",
                "parameters": {"weights": [0.5, 0.5]}
            }
        }
    ]
}
requests.put(pipeline_url, json=pipeline_data, auth=auth, verify=False)
print("Hibrit Arama Pipeline'ı yüklendi.")

# 3. İNDEKS OLUŞTURMA (Faiss Motoru ile)
index_name = "destek_indeksi"
if client.indices.exists(index=index_name):
    client.indices.delete(index=index_name)

index_body = {
    "settings": {"index": {"knn": True}},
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
}
client.indices.create(index=index_name, body=index_body)

# 4. ÖRNEK VERİLERİ YÜKLEME
client.index(index=index_name, id="1", body={"icerik": "Kablosuz kulaklığınızı eşleştirmek için kutunun arkasındaki düğmeye 5 saniye basılı tutun.", "metin_vektoru": [0.15, 0.85, 0.45]})
client.index(index=index_name, id="2", body={"icerik": "Mavi ışık yanıp söndüğünde bluetooth bağlantısı kurulmaya hazırdır.", "metin_vektoru": [0.91, 0.12, 0.05]})
print("Örnek dökümanlar indekslendi.")

# 5. ŞEMA 1 TESTİ: RAG WITH VECTOR RETRIEVAL (Sadece Vektör)
print("\n--- ŞEMA 1: Sadece Vektörel Arama Sonucu ---")
vektor_sorgu = {
    "size": 1,
    "query": {"knn": {"metin_vektoru": {"vector": [0.20, 0.80, 0.40], "k": 1}}}
}
res1 = client.search(index=index_name, body=vektor_sorgu)
print(res1['hits']['hits'][0]['_source']['icerik'])

# 6. ŞEMA 2 TESTİ: RAG WITH HYBRID SEARCH (Vektör + Metin)
print("\n--- ŞEMA 2: Hibrit Arama Sonucu ---")
hibrit_sorgu = {
    "query": {
        "hybrid": {
            "queries": [
                {"match": {"icerik": "mavi ışık"}},
                {"knn": {"metin_vektoru": {"vector": [0.20, 0.80, 0.40], "k": 1}}}
            ]
        }
    }
}
# Hibrit sorgularda oluşturdumuz pipeline'ı parametre olarak ekliyoruz
res2 = client.search(index=index_name, body=hibrit_sorgu, params={"search_pipeline": "hibrit_pipeline"})
for hit in res2['hits']['hits']:
    print(f"Skor: {hit['_score']} | İçerik: {hit['_source']['icerik']}")
