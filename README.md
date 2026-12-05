# Kubernetes (K8s) – Fundamenty i Notatki Inżynierskie

Repozytorium dokumentujące proces nauki orkiestracji kontenerów, architektury klastrów oraz wdrażania aplikacji w ekosystemie Kubernetes.

---

## 1. Dlaczego Kubernetes? (Docker vs K8s)

* **Pojedynczy Docker:** Świetny do uruchamiania kontenerów na jednej maszynie (lokalnie / w testach).
* **Problem skali produkcyjnej:** Gdy aplikacja działa na 10–50 maszynach wirtualnych (np. AWS EC2), Docker sam z siebie nie poradzi sobie z:
  * **Autonaprawą:** Jeśli serwer ulegnie awarii, kontenery muszą zostać natychmiast przeniesione na inną maszynę.
  * **Skalowaniem:** Zwiększaniem i zmniejszaniem liczby kontenerów w zależności od obciążenia (CPU/RAM/ruch).
  * **Routingiem ruchu:** Balansowaniem zapytań użytkowników pomiędzy wieloma kopiami tej samej aplikacji.
  * **Zero-Downtime Deployment:** Płynną aktualizacją aplikacji wersja po wersji bez przestojów w działaniu.

**Kubernetes (K8s)** to orkiestrator kontenerów. Traktuje pulę maszyn jak jeden wielki komputer i zarządza cyklem życia kontenerów.

---

## 2. Kluczowa Zasada: Stan Pożądany (*Desired State*)

Kubernetes działa deklaratywnie w ciągłej pętli kontrolnej:
1. Użytkownik deklaruje stan pożądany w pliku YAML (np. *„Chcę dokładnie 3 kopie kontenera X”*).
2. K8s bezustannie porównuje **stan aktualny** ze **stanem pożądanym**.
3. W razie rozbieżności (np. padnięcie kontenera), K8s natychmiast podejmuje akcję naprawczą.

---

## 3. Architektura Klastra

Klaster dzieli się na dwa typy węzłów (*nodes*):

```text
[ Ty / kubectl / CI/CD ]
       │ (HTTPS / port 6443)
       ▼
┌───────────────────────── CONTROL PLANE ─────────────────────────┐
│                                                                 │
│   kube-apiserver  ◄────►  etcd (baza stanu klucz-wartość)       │
│        ▲                                                        │
│        ├──────────────►  kube-scheduler (wybór węzła)           │
│        └──────────────►  kube-controller-manager (strażnik)     │
└────────┬────────────────────────────────────────────────────────┘
         │
         │ (zarządzanie węzłami)
         ▼
┌──────────────────────── WORKER NODE ────────────────────────────┐
│  kubelet (agent lokalny) ──► containerd (silnik kontenerów)     │
│  kube-proxy (reguły sieciowe i routing IP)                      │
│                                                                 │
│  ┌─────────────────────── POD ───────────────────────────────┐  │
│  │  [Kontener App] (wspólne IP Poda, porty i wolumeny)       │  │
│  └───────────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────────┘
```

### A. Control Plane (Mózg klastra)
* **`kube-apiserver`:** Jedyny punkt wejścia do klastra. Obsługuje zapytania API, autoryzuje i przetwarza polecenia `kubectl`.
* **`etcd`:** Niezwykle szybka, rozproszona baza danych klucz-wartość. Zapisuje kompletny stan klastra.
* **`kube-scheduler`:** Przydziela nowo utworzone Pody do konkretnych Worker Nodes na podstawie dostępnych zasobów (CPU/RAM).
* **`kube-controller-manager`:** Pętla kontrolna pilnująca stanu pożądanego (np. reaguje na śmierć węzła lub Poda).

### B. Worker Nodes (Węzły wykonawcze)
* **Container Runtime (np. `containerd`):** Silnik odpowiedzialny za pobieranie obrazów i uruchamianie kontenerów.
* **`kubelet`:** Agent działający na węźle, odbiera polecenia z `kube-apiserver` i nadzoruje stan kontenerów.
* **`kube-proxy`:** Odpowiada za reguły sieciowe (firewall, IP tables) i trasowanie ruchu do odpowiednich Podów.

---

## 4. Czym jest Pod?

* **Najmniejsza, niepodzielna jednostka wykonawcza** w Kubernetesie (K8s nie zarządza bezpośrednio czystym kontenerem).
* **Kapsuła / otoczka** dla jednego lub rzadziej kilku ściśle powiązanych kontenerów.
* **Wspólne zasoby:** Kontenery wewnątrz jednego Poda dzielą ten sam adres IP, przestrzeń portów (`localhost`) oraz wolumeny dyskowe.
* **Śmiertelność (*Ephemeral*):** Pody nie są naprawiane. Gdy Pod ulegnie awarii, zostaje zniszczony, a w jego miejsce powstaje nowy (z nowym adresem IP).

### Anatomia manifestu YAML (4 filary)

Każdy plik w K8s opiera się na 4 polach:
1. `apiVersion` – wersja API obsługująca dany zasób.
2. `kind` – typ obiektu (np. `Pod`, `Deployment`, `Service`).
3. `metadata` – metadane identyfikacyjne (`name`, `labels`, `namespace`).
4. `spec` – techniczna specyfikacja stanu pożądanego (obraz, porty, limity, środowisko).

---

## 5. Podstawowe komendy diagnostyczne (CLI)

```bash
# Sprawdzenie dostępnych węzłów w klastrze
kubectl get nodes

# Wdrożenie manifestu YAML do klastra
kubectl apply -f sciezka/do/pliku.yaml

# Lista uruchomionych Podów
kubectl get pods

# Szczegółowa inspekcja Poda (Events, status, błędy kontenera)
kubectl describe pod <nazwa-poda>

# Usunięcie Poda
kubectl delete pod <nazwa-poda>
```
## 📌 Etap 2: Deploymenty, Skalowanie i Zarządzanie Wydaniami

### 1. Kluczowe koncepcje

* **Dlaczego nie używamy „nagich” Podów:** 
  Pojedynczy Pod (`kind: Pod`) jest jednostką śmiertelną (ephemeral) bez mechanizmu samoleczenia. Po awarii procesu lub usunięciu węzła Pod umiera na stałe.
* **Rola Deploymentu:**
  Zarządza deklaratywnym stanem aplikacji (*Desired State*). Zapewnia **samoleczenie** (odtworzenie uszkodzonych instancji) oraz **skalowanie**.
* **Deployment vs ReplicaSet:**
  Deployment zarządza wersjami i strategią wdrożeń (Rolling Update), tworząc pod spodem obiekt **ReplicaSet**, który bezpośrednio odpowiada za pilnowanie stałej liczby działających Podów (`replicas: N`).
* **Rolling Update (Wdrożenie bez przestojów):**
  Domyślna strategia w K8s: najpierw uruchamiany jest nowy Pod z nową wersją obrazu, czeka na osiągnięcie gotowości, a dopiero potem ubijany jest stary Pod. Użytkownik nie odczuwa przerwy w działaniu.
* **Configuration Drift (Rozjazd stanu):**
  Użycie doraźnego cofnięcia `kubectl rollout undo` zmienia stan w klastrze, ale nie zmienia pliku `.yaml` na dysku. Kolejne wywołanie `kubectl apply` nadpisze cofniętą wersję wartością z pliku. W metodyce GitOps po awaryjnym cofnięciu w klastrze zawsze należy wykonać `git revert` w repozytorium.

---

### 2. Przykładowy manifest Deploymentu

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: moj-deployment
  labels:
    app: moja-aplikacja
spec:
  replicas: 3
  selector:
    matchLabels:
      app: moja-aplikacja
  template:
    metadata:
      labels:
        app: moja-aplikacja
    spec:
      containers:
        - name: app-kontener
          image: nginx:alpine
          ports:
            - containerPort: 80
```
| Polecenie                                     | Zastosowanie                                                      |
|-----------------------------------------------|-------------------------------------------------------------------|
| kubectl apply -f <plik.yaml>                  | Wdrożenie lub aktualizacja deklaratywna zasobów z pliku           |
| kubectl get deployments                       | Lista aktywnych Deploymentów, liczba żądanych i dostępnych replik |
| kubectl get pods                              | Lista Podów (zwracaj uwagę na kolumny STATUS oraz AGE)            |
| kubectl delete pod <nazwa-poda>               | Ręczne usunięcie Poda (test mechanizmu samoleczenia)              |
| kubectl port-forward pod/<nazwa> 8080:80      | Tymczasowy tunel diagnostyczny z localhost do portu w Podzie      |
| kubectl scale deployment <nazwa> --replicas=5 | Doraźne wyskalowanie liczby Podów w locie                         |
| kubectl rollout status deployment <nazwa>     | Śledzenie procesu wymiany Podów na żywo podczas aktualizacji      |
| kubectl rollout history deployment <nazwa>    | Sprawdzenie historii wdrożonych rewizji                           |
| kubectl rollout undo deployment <nazwa>       | Awaryjne wycofanie do poprzedniej rewizji                         |

## 📌 Etap 3: Konfiguracja (ConfigMap & Secret) i Pamięć Trwała (PV & PVC)

### 1. Separacja konfiguracji (12-Factor App)
* **Zasada jednego obrazu:** Ten sam obraz kontenera działa na `dev`, `staging` i `prod`. Nigdy nie hardkodujemy zmiennych ani haseł w obrazie.
* **ConfigMap:** Przechowuje jawne parametry konfiguracyjne (np. URL-e, porty, flagi środowiskowe).
* **Secret:** Przechowuje dane poufne (hasła, tokeny, klucze API) – w manifeście podawane jako `stringData` (kodowane automatycznie do base64).
* **Wstrzykiwanie:** Wartości trafiają do kontenera przez sekcję `env` (`configMapKeyRef` / `secretKeyRef`) lub jako zamontowane pliki w wolumenie.

### 2. Pamięć trwała (Storage)
* **Problem ulotności:** Kontenery w Podach są domyślnie bezstanowe (*ephemeral*). Po awarii Poda wszystkie dane na dysku znikają.
* **PersistentVolume (PV):** Fizyczny zasób dyskowy (np. wolumen w chmurze, katalog na węźle).
* **PersistentVolumeClaim (PVC):** Deklaratywne żądanie pamięci przez aplikację (np. „potrzebuję 1Gi w trybie ReadWriteOnce”).
* **Cykl życia:** K8s automatycznie paruje PVC z PV (`Bound`). Gdy Deployment podepnie PVC jako wolumen, dane w zamontowanym katalogu przetrwają restarty, skalowanie i zabicie Poda.

---

### Podręczne komendy diagnostyczne

| Polecenie                                          | Zastosowanie                                                      |
| ---------------------------------------------------|-------------------------------------------------------------------|
| `kubectl get cm,secret`                            | Podgląd utworzonych obiektów ConfigMap i Secret                   |
| `kubectl exec deploy/<nazwa> -- env`               | Sprawdzenie zmiennych środowiskowych wewnątrz kontenera           |
| `kubectl get pvc,pv`                               | Weryfikacja stanu roszczeń dyskowych (`STATUS: Bound`)            |
| `kubectl exec deploy/<nazwa> -- sh -c "<komenda>"` | Wykonanie szybkiego polecenia w kontenerze (np. inspekcja plików) |

## 📌 Etap 4: Projekt Warsztatowy – Aplikacja Dwuwarstwowa (Adminer + PostgreSQL)

### 1. Architektura rozwiązania
Projekt łączy wszystkie podstawowe mechanizmy Kubernetesa w jeden działający system składający się z warstwy danych oraz bezstanowej warstwy aplikacyjnej:

```text
[ Przeglądarka: localhost:8081 ]
              │
              ▼
┌───────────────────────────────┐
│  Service: adminer-service     │  (type: LoadBalancer, port 8081 -> 8080)
└──────────────┬────────────────┘
               │ (Load Balancing)
       ┌───────┴───────┐
       ▼               ▼
┌─────────────┐ ┌─────────────┐
│ Pod Adminer │ │ Pod Adminer │  (Deployment: 2 repliki, env: postgres-service)
└──────┬──────┘ └──────┬──────┘
       └───────┬───────┘
               │ (Wewnętrzny DNS klastra: postgres-service:5432)
               ▼
┌───────────────────────────────┐
│  Service: postgres-service    │  (type: ClusterIP, port 5432 -> 5432)
└──────────────┬────────────────┘
               │
               ▼
┌───────────────────────────────┐
│  Pod PostgreSQL (1 replika)   │  (ConfigMap + Secret)
└──────────────┬────────────────┘
               │ montuje /var/lib/postgresql/data
               ▼
┌───────────────────────────────┐
│  PVC: postgres-pvc (1Gi)      │  (Trwały dysk przeżywający restarty Podów)
└───────────────────────────────┘
```
### 2. Zastosowane komponenty i wnioski z wdrożenia

* **Warstwa danych (`06-projekt-db/`):**
  * **PostgreSQL (`Deployment`):** Uruchomiony w 1 replice (`postgres:16-alpine`), aby uniknąć konfliktów zapisu na pojedynczym wolumenie `ReadWriteOnce`.
  * **Separacja konfiguracji (`ConfigMap` & `Secret`):** Nazwa bazy (`POSTGRES_DB`) i użytkownik (`POSTGRES_USER`) pobierane z `postgres-config` (`configMapKeyRef`), a hasło (`POSTGRES_PASSWORD`) wstrzykiwane bezpiecznie z `postgres-secret` (`secretKeyRef`).
  * **Trwałość danych (`PVC`):** Wolumen `postgres-pvc` podmontowany pod `/var/lib/postgresql/data`. Zapisane rekordy przetrwały całkowite usunięcie Poda bazy danych.
  * **Izolacja sieciowa (`ClusterIP`):** Serwis `postgres-service` udostępnia bazę na porcie `5432` wyłącznie wewnątrz klastra.

* **Warstwa aplikacyjna (`07-projekt-app/`):**
  * **Adminer (`Deployment`):** Uruchomiony w wielu replikach (`adminer:latest`), korzystający ze zmiennej `ADMINER_DEFAULT_SERVER=postgres-service`.
  * **Service Discovery (CoreDNS):** Aplikacja nie używa adresów IP Podów – łączy się z bazą po stałej nazwie serwisu `postgres-service`, którą wewnętrzny DNS Kubernetesa tłumaczy na aktualny adres IP.
  * **Dostęp zewnętrzny (`LoadBalancer`):** Serwis `adminer-service` mapuje zewnętrzny port `8081` na wewnętrzny port kontenera `8080`.

---

### 3. Przeprowadzone testy odporności (Chaos Engineering)

| Scenariusz testowy | Wykonana akcja | Rezultat w klastrze |
| :--- | :--- | :--- |
| **1. Przetrwanie danych po awarii** | Usunięcie wszystkich Podów bazy i aplikacji (`kubectl delete pod -l ...`) | Deploymenty natychmiast odtworzyły Pody; dane w bazie pozostały nienaruszone dzięki `PVC`. |
| **2. Skalowanie dynamiczne** | Zwiększenie replik aplikacji (`kubectl scale ... --replicas=4`) | `Service` automatycznie zarejestrował 4 nowe adresy IP Podów w puli `Endpoints`. |
| **3. Błąd konfiguracji DNS** | Podmiana nazwy serwera bazy na nieistniejącą i przywrócenie poprawnej | Natychmiastowa diagnoza błędu połączenia oraz płynny powrót do pracy po korekcie manifestu (`kubectl apply`). |

## 📌 Etap 5: Izolacja Środowisk – Namespaces (Przestrzenie Nazw)

### 1. Idea i zastosowanie
* **Logiczny podział klastra:** Pozwala uruchomić wiele odizolowanych środowisk (np. `dev`, `staging`, `prod`) lub projektów na jednym fizycznym klastrze K8s.
* **Izolacja nazw:** W obrębie tego samego Namespace'u nazwy obiektów muszą być unikalne, ale w dwóch różnych Namespace'ach mogą istnieć zasoby o identycznych nazwach (np. `postgres-service` w `dev` i `postgres-service` w `prod`).
* **Zasoby lokalne vs globalne:**
  * *Namespaced:* `Pod`, `Deployment`, `Service`, `ConfigMap`, `Secret`, `PVC`.
  * *Cluster-scoped (globalne):* `Namespace`, `PersistentVolume` (PV), `Node`, `StorageClass`.

---

### 2. Komunikacja DNS między Namespace'ami
* W ramach jednego Namespace'u wystarczy krótka nazwa serwisu: `http://<nazwa-serwisu>`
* Między różnymi Namespace'ami wymagane jest podanie przestrzeni nazw:
  `http://<nazwa-serwisu>.<nazwa-namespace>.svc.cluster.local` (w skrócie: `http://<nazwa-serwisu>.<nazwa-namespace>`).

---

### 3. Podręczne komendy dla Namespaces

| Polecenie | Zastosowanie |
| :--- | :--- |
| `kubectl get ns` | Wyświetlenie wszystkich przestrzeni nazw w klastrze |
| `kubectl get pods -n <nazwa>` | Wyświetlenie Podów tylko z wybranej przestrzeni nazw |
| `kubectl get pods -A` | Wyświetlenie Podów ze wszystkich przestrzeni nazw jednocześnie |
| `kubectl config set-context --current --namespace=<nazwa>` | Zmiana domyślnego Namespace'u w bieżącym kontekście (brak konieczności używania `-n`) |

## 📌 Etap 6: Routing Ruchu HTTP/HTTPS – Ingress i Ingress Controller

### 1. Idea i architektura
* **Problem wielu portów i IP:** Wystawianie każdej aplikacji osobnym serwisem `LoadBalancer` jest kosztowne w chmurze i niewygodne (wymaga wielu adresów IP lub portów).
* **Pojedynczy punkt wejścia:** **Ingress** działa w warstwie aplikacji (HTTP/HTTPS – warstwa 7 OSI) jako inteligentne Reverse Proxy przed całym klastrem.
* **Dwa niezbędne elementy:**
  * **`Ingress` (obiekt YAML):** Deklaratywny zestaw reguł routingu (np. przekierowanie ruchu na podstawie nazwy hosta lub ścieżki URL).
  * **`Ingress Controller`:** Fizyczny komponent w klastrze (np. Pod z NGINX), który czyta reguły z obiektów `Ingress` i faktycznie kieruje ruch do wewnętrznych serwisów `ClusterIP`.

```text
[ Przeglądarka: alfa.localhost / beta.localhost ]
                       │
                       ▼
       ┌───────────────────────────────┐
       │   NGINX Ingress Controller    │  (Pojedyncza brama wejściowa)
       └───────┬───────────────┬───────┘
               │               │
  host: alfa.localhost    host: beta.localhost
               ▼               ▼
    ┌─────────────────┐ ┌─────────────────┐
    │ alfa-service    │ │ beta-service    │  (type: ClusterIP)
    └─────────────────┘ └─────────────────┘
```
### 2. Praktyczne wnioski i komendy

* **Subdomeny lokalne:** Przeglądarki automatycznie kierują ruch dla `*.localhost` na `127.0.0.1`, co pozwala testować routing po domenach bez edycji pliku `hosts`.
* **Obejście zajętego portu 80 na hoście:** Gdy port `80` w systemie operacyjnym jest zajęty przez inną usługę (`EXTERNAL-IP: <pending>`), ruch do kontrolera można wystawić lokalnie na dowolnym wolnym porcie za pomocą przekierowania portów.

| Polecenie | Zastosowanie |
| :--- | :--- |
| `kubectl get ingress` | Sprawdzenie reguł routingu, obsługiwanych hostów i przypisanego adresu |
| `kubectl get pods,svc -n ingress-nginx` | Kontrola stanu samego kontrolera Ingress w jego dedykowanym Namespace |
| `kubectl port-forward -n ingress-nginx svc/ingress-nginx-controller 8085:80` | Lokalne wystawienie bramy Ingress na porcie `8085` |

### 3. Routing po ścieżkach URL (`path`) i `rewrite-target`

* **Problem dopasowania ścieżek:** Gdy aplikacja wewnątrz kontenera nasłuchuje na głównym katalogu `/`, a w Ingressie wystawiamy ją pod prefiksem (np. `/adminer`), konieczne jest wycięcie tego prefiksu przed przekazaniem zapytania do Poda.
* **Przechwytywanie grup (Regex):**
  * Zapis `path: /adminer(/|$)(.*)` z `pathType: ImplementationSpecific` dzieli ścieżkę na grupy:
    * `$1` (`(/|$)`) – upewnia się, że po nazwie występuje ukośnik lub koniec adresu (chroni przed dopasowaniem np. `/adminer-test`).
    * `$2` (`(.*)`) – przechwytuje całą resztę ścieżki (np. pliki `.css`, podstrony).
  * Adnotacja `nginx.ingress.kubernetes.io/rewrite-target: /$2` przekazuje do kontenera wyłącznie `/` oraz zawartość drugiej grupy.
* **Izolacja usług za Ingressem:** Serwisy ukryte za Ingressem (np. `adminer-service`) nie wymagają typu `LoadBalancer` – wystarcza wewnętrzny `ClusterIP`.

## 📌 Etap 7: Kontrola Zdrowia Kontenerów – Liveness & Readiness Probes

### 1. Różnica między sondami

| Rodzaj sondy | Co sprawdza? | Reakcja Kubernetesa na awarię |
| :--- | :--- | :--- |
| **`readinessProbe`** *(Sonda gotowości)* | Czy aplikacja jest gotowa na przyjmowanie ruchu (np. zakończyła rozruch, ma połączenie z bazą)? | **Usuwa IP Poda z puli `Endpoints` serwisu** (`READY: 0/1`), odcinając ruch z `Service` i `Ingress`. **Nie restartuje** kontenera. |
| **`livenessProbe`** *(Sonda żywotności)* | Czy główny proces aplikacji działa i nie uległ zakleszczeniu (deadlock)? | **Zabija i restartuje kontener** (`RESTARTS +1`), wymuszając powrót do zdrowego stanu. |
| **`startupProbe`** *(Sonda startowa)* | Czy powolna aplikacja zakończyła swoje pierwsze uruchamianie? | Wstrzymuje działanie pozostałych sond do momentu pierwszego sukcesu (chroni przed przedwczesnym zabiciem przy długim starcie). |

---

### 2. Mechanizmy sprawdzania i wnioski praktyczne

* **Trzy metody testowania:**
  * `httpGet` – sprawdzenie kodu odpowiedzi HTTP (`200–399` = sukces) na wskazanym porcie i ścieżce (np. `/healthz`).
  * `tcpSocket` – próba nawiązania połączenia TCP na wskazanym porcie (np. `5432` dla baz danych).
  * `exec` – wykonanie polecenia wewnątrz kontenera (kod wyjścia `0` = sukces).
* **Zasada separacji:** `livenessProbe` powinna sprawdzać wyłącznie stan wewnętrzny samego procesu aplikacji, a nie zewnętrznych zależności (np. bazy danych), aby chwilowa niedostępność bazy nie wywołała lawiny restartów wszystkich Podów.

## 📌 Etap 8: Zarządzanie Zasobami – Resources (`requests` i `limits`)

### 1. Różnica między `requests` a `limits`

| Parametr | Rola w klastrze | Kto egzekwuje? |
| :--- | :--- | :--- |
| **`requests`** *(Gwarancja)* | Minimalna ilość CPU i RAM rezerwowana dla kontenera przed startem. | **Scheduler** – jeśli żaden węzeł nie ma tyle wolnych zasobów, Pod pozostaje w stanie **`Pending`**. |
| **`limits`** *(Twardy sufit)* | Maksymalna ilość zasobów, jaką kontener może zużyć w szczycie obciążenia. | **Kubelet & Linux Kernel** – blokują przekroczenie wyznaczonej granicy. |

---

### 2. Reakcja systemu na przekroczenie limitów i jednostki

* **Przekroczenie limitu CPU (`Throttling`):** Procesor jest zasobem ściśliwym – kontener **nie jest zabijany**, lecz dławiony (aplikacja zwalnia, ale działa dalej). Jednostki: `1000m` = `1` pełny rdzeń vCPU.
* **Przekroczenie limitu RAM (`OOMKilled`):** Pamięć jest zasobem nieściśliwym – jądro Linuxa natychmiast **zabija kontener** (status `OOMKilled` i wzrost `RESTARTS`). Jednostki: `64Mi`, `256Mi`, `1Gi`.

## 🏆 Projekt Warsztatowy #2: Produkcyjna Aplikacja Trójwarstwowa (`shop-prod`)

Kompletne, odizolowane środowisko wdrożeniowe łączące wszystkie kluczowe mechanizmy Kubernetesa:

* **Izolacja (`Namespace`):** Wszystkie zasoby wydzielone w przestrzeni nazw `shop-prod`.
* **Warstwa Prezentacji i API (`Frontend` + `Backend`):**
  * Po 2 repliki każdego mikroserwisu (`nginx:alpine` oraz `hashicorp/http-echo`) ukryte za wewnętrznymi serwisami `ClusterIP`.
  * Konfiguracja wstrzykiwana dynamicznie przez `ConfigMap` (`backend-config`).
  * Kontrola stanu za pomocą sond `httpGet` (`readinessProbe` + `livenessProbe`) oraz limity CPU/RAM (`requests`/`limits`).
* **Brama Wejściowa (`Ingress`):**
  * Wspólna domena `sklep.localhost` z routingiem opartym o ścieżki URL (`/` $\rightarrow$ Frontend, `/api` $\rightarrow$ Backend) z wykorzystaniem `rewrite-target: /$2`.
* **Warstwa Danych (`PostgreSQL`):**
  * Dane uwierzytelniające przechowywane w `Secret` (`db-secret`) i montowane przez `envFrom`.
  * Trwałość danych zapewniona przez `PersistentVolumeClaim` (`db-pvc`, `1Gi`) z podkatalogiem `subPath: postgres`.
  * Monitorowanie dostępności portu `5432` przy pomocy sond `tcpSocket`.

## 🏆 Projekt Warsztatowy #3: Platforma Blogowa CMS (`blog-prod`)

Kompletna architektura CMS złożona z trzech współpracujących usług w izolowanym środowisku `blog-prod`:

* **Baza Danych (`MySQL 8.0`):**
  * Dane dostępowe przechowywane w `Secret` (`mysql-secret`) i wstrzykiwane w całości przez `envFrom`.
  * Trwałość plików bazy zapewniona przez `PersistentVolumeClaim` (`mysql-pvc`, `2Gi`) montowany z parametrem `subPath: mysql`.
  * Dostępność monitorowana sondami `tcpSocket` na porcie `3306` oraz dedykowanymi limitami pamięci (`1Gi`).
* **Panel Administracyjny (`Adminer`):**
  * Usługa pomocnicza (`ClusterIP`, port `80` $\rightarrow$ `8080`) umożliwiająca zarządzanie bazą `mysql-service` przez przeglądarkę.
* **Warstwa Aplikacji (`WordPress`):**
  * 2 repliki (`wordpress:php8.2-apache`) łączące się z bazą za pomocą mapowania konkretnych kluczy z sekretu (`secretKeyRef`).
  * Kontrola gotowości i żywotności za pomocą sond `httpGet`.
* **Brama Wejściowa (`Ingress`):**
  * Wspólna domena `blog.localhost` obsługująca jednocześnie ruch aplikacji głównej (`/` $\rightarrow$ `wordpress-service`) oraz panelu bazy (`/db` $\rightarrow$ `adminer-service`) przy użyciu `rewrite-target: /$2`.

  ## 📦 Etap: Helm – Menedżer Pakietów i Szablonowanie (`10-helm/`)

Automatyzacja wdrożeń poprzez zastąpienie statycznych manifestów reużywalnymi pakietami (Charts):

## 📦 Etap: Helm – Menedżer Pakietów i Szablonowanie (`10-helm/`)

Automatyzacja wdrożeń poprzez zastąpienie statycznych manifestów reużywalnymi pakietami (Charts):

* **Zarządzanie gotowymi pakietami:**
  * Instalacja, aktualizacja, podgląd historii oraz natychmiastowe wycofywanie zmian do poprzednich rewizji.
  * Nadpisywanie domyślnej konfiguracji z poziomu CLI (`--set`) oraz dedykowanych plików wartości (`-f values.yaml`).
* **Własny Chart (`moja-aplikacja`):**
  * Budowa struktury pakietu (`Chart.yaml`, `values.yaml`, `templates/`).
  * Dynamiczne wstrzykiwanie parametrów za pomocą silnika szablonów Go (`{{ .Release.Name }}`, `{{ .Values... }}` oraz `{{- toYaml ... | nindent ... }}`).
  * Uruchomienie wielu odizolowanych środowisk (`app-dev` i `app-prod`) z jednego wspólnego szablonu.

### 🛠️ Ściągawka komend Helm (Cheatsheet)

| Cel | Polecenie |
| :--- | :--- |
| **Repozytoria** | `helm repo add <nazwa> <url>` / `helm repo update` |
| **Podgląd domyślnego `values.yaml`** | `helm show values <repo/chart> > custom-values.yaml` |
| **Renderowanie YAML na sucho (bez wdrożenia)** | `helm template <release> <sciezka-do-chartu>` |
| **Walidacja składni Chartu** | `helm lint <sciezka-do-chartu>` |
| **Generowanie nowego szkieletu Chartu** | `helm create <nazwa-chartu>` |
| **Instalacja z nadpisaniem parametrów (`--set`)** | `helm install <release> <chart> -n <ns> --create-namespace --set klucz=wartosc` |
| **Instalacja z własnego pliku konfiguracyjnego** | `helm install <release> <chart> -n <ns> -f custom-values.yaml` |
| **Lista zainstalowanych wydań (Releases)** | `helm list -n <ns>` (lub `-A` dla wszystkich namespace'ów) |
| **Aktualizacja wdrożenia (`upgrade`)** | `helm upgrade <release> <chart> -n <ns> --set klucz=nowa_wartosc` |
| **Historia zmian (rewizji) wydania** | `helm history <release> -n <ns>` |
| **Cofnięcie wdrożenia do wybranej wersji (`rollback`)** | `helm rollback <release> <numer_rewizji> -n <ns>` |
| **Całkowite usunięcie wydania z klastra** | `helm uninstall <release> -n <ns>` |

* **Zaawansowane szablonowanie (Helm Level 2):**
  * Centralizacja powtarzalnych etykiet i metadanych w pliku pomocniczym `templates/_helpers.tpl` z użyciem `{{- define ... }}` oraz `{{- include ... | nindent ... }}`.
  * Warunkowe tworzenie zasobów (np. opcjonalny `Ingress`) za pomocą bloków `{{- if .Values.ingress.enabled }} ... {{- end }}`.
  * Zarządzanie wieloma środowiskami poprzez dedykowane pliki profili konfiguracyjnych (`values-dev.yaml` oraz `values-prod.yaml`) podawane flagą `-f`.

  * **Moduł 12: Observability — diagnostyka i monitoring (`12-observability/`):**
  * Wdrożenie `metrics-server` oraz diagnostyka zużycia zasobów (`kubectl top nodes/pods`) i zdarzeń klastra (`kubectl get events`), wraz z symulacją przekroczenia limitów pamięci RAM (`OOMKilled` w `01-oom-test.yaml`).
  * Instalacja i konfiguracja pełnego stosu monitoringu (`kube-prometheus-stack`: Prometheus, Grafana, Node Exporter, kube-state-metrics) za pomocą Helm z niestandardowym plikiem wartości (`values-monitoring.yaml`).

  Oficjalne przejście na rozwijanie Homelabu i wykorzystywanie zdobytej wiedzy w praktyce!