# Flutter'ın önerdiği MVVM mimarisine geç

Durum: Kabul edildi — 3 Aralık 2026

## Karar

Uygulama Flutter'ın resmi mimari rehberindeki katmanlara taşınır (docs.flutter.dev/app-architecture, Flutter 3.50):

- **View + ViewModel, ekran başına bir çift.** ViewModel `ChangeNotifier`'dır, ekranla doğar ve ölür (`ViewModelHost`), ekrana kurucu parametresi olarak geçer. Ekranın gösterdiği durum ve eylemler ViewModel'dedir; ekran çizer, controller'ları ve tek seferlik diyalogları yönetir. Ekran ViewModel'i `ListenableBuilder` ile, yalnız ilgili parçada dinler.
- **Repository paylaşılan verinin tek kaynağıdır.** Birden çok ekranın okuduğu veri (oturum sahibi, başvurular, işveren ilanları...) repository'de durur; değişikliği yalnız o yapar, önbellek ve tazeleme kuralı onundur. Repository ekran bayrağı (`isLoading`, `errorMessage`) taşımaz. Servisler bugünkü gibi durumsuzdur ve repository'nin arkasında kalır.
- **Eylemler `Command`, sonuçlar `Result`.** Her eylemin kendi `running` / `error` / `completed` durumu vardır; çift dokunma ikinci isteği atmaz. Repository hatayı fırlatmaz, `Result` döndürür. `Result`'ın hata tarafı `Failure` (`dart:core`'un `Error`'unu gölgelemesin diye) ve tipi `ApiException`'dır.
- **Bağımlılıklar `provider` ile verilir**, rehberin önerdiği gibi. Riverpod, Bloc ya da başka bir durum paketi eklenmez.
- **Yükleme ekranı bekletmez.** Elde veri varsa gösterilir, tazeleme arkada yapılır ve sayfa geçişi bitince başlar (`afterRouteTransition`). Ekrana yalnız gösterdiği şey değişince bildirim gider.

## Bağlam

Durum, `main.dart`'ta kayıtlı yirmi global `ChangeNotifier`'da tutuluyordu. Her biri hem paylaşılan veriyi hem tek ekranın yükleniyor/hata bayraklarını taşıyordu. `context.watch` 57 yerde geçiyordu (`select` 5 yerde), ekranların çoğu açılışta veriyi yeniden çekiyordu. Sonuç olarak bir ekrandaki sessiz tazeleme, arkada açık duran sekmeleri de sayfa geçişinin ortasında yeniden kuruyor ve geçiş takılıyordu. Bu, debug modda da istenmiyor.

Page/PageModel ayrımındaki PageModel `part` dosyasında soyut bir `State`'ti, ViewModel değildi: durum widget ağacına bağlı kalıyor, test edilmesi için ekranın kurulması gerekiyordu.

Riverpod 3 topluluk yazılarında sık öneriliyor ama resmi rehber `ChangeNotifier` + `provider` ile kuruluyor ve sürümümüzü (3.50) yansıtıyor. Paket değiştirmek her ekranı yeniden yazmak demek; aynı kazanç mevcut paketle alınabiliyor.

## Sonuçlar

- Geçiş ekran ekran ve ayrı PR'larla yapılır. Pilot başvuru ekranıdır (`ApplyViewModel`).
- Sırada global sağlayıcıların repository'ye dönüşmesi var. `UserProvider` → `UserRepository` ilk adım: ekran bayrakları sağlayıcıdan ekranların komutlarına taşınır.
- Yeni ekran ViewModel ile yazılır. Taşınmamış ekranlardaki PageModel, taşınana kadar geçerli kalır.
- CONTRIBUTING.md ve AGENTS.md bu kuralları anlatır. Page/PageModel bölümü yeni ekranlar için geçerli değildir.
