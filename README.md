# okskoe-flutter-host

Тестовый нативный хост для веб-приложения (Vite + React SPA): открывает его в
`flutter_inappwebview` и реализует JS ↔ Flutter мост. Dev-инструмент, не продукт.

## Запуск

```bash
flutter pub get
```

Веб (в проекте веба), чтобы был доступен по сети:

```bash
npm run dev -- --host
```

Хост:

```bash
flutter run -d "iPhone 16 Pro"     # iOS-симулятор (список: flutter devices)
flutter run -d emulator-5554       # Android-эмулятор
```

Android-эмулятор можно поднять так: `flutter emulators --launch Pixel_8`.

## Адреса

| Где               | URL по умолчанию        | Почему                                  |
|-------------------|-------------------------|-----------------------------------------|
| iOS-симулятор     | `http://localhost:5173` | симулятор делит сеть с Mac              |
| Android-эмулятор  | `http://10.0.2.2:5173`  | `10.0.2.2` — это localhost хост-машины  |

Последний введённый URL сохраняется (shared_preferences).
Cleartext http разрешён: Android — `usesCleartextTraffic`, iOS — `NSAllowsLocalNetworking`
+ `NSAllowsArbitraryLoadsInWebContent`.

## Web Inspector

- iOS: Safari → Develop → Simulator → страница.
- Android: Chrome → `chrome://inspect` → WebView → inspect.

## Мост

WebView занимает весь экран edge-to-edge под прозрачными статус-баром и навигацией
(на iOS отключён автосдвиг контента — `contentInsetAdjustmentBehavior: NEVER`), так что
отступы веб берёт только из `getSafeAreaInsets` (`MediaQuery.viewPadding`, логические px).

Строка URL и debug-панель спрятаны: полупрозрачная круглая кнопка (число — записей в логе)
открывает их оверлеем снизу; кнопку можно перетаскивать, тап по заголовку панели — закрыть.

Хендлеры: `hideLoader`, `close`, `openDeeplink`, `openExternalUrl`, `share`, `vibrate`,
`getSafeAreaInsets`. Все вызовы — в debug-панели, в SnackBar и в консоли с префиксом
`[host]`; console веба — с префиксом `[web]`.
Навигация на `magnit*://` отменяется и логируется как `navigation fallback: <url>`.

Вебу нужен токен в query: `http://localhost:3003/?token=…` (иначе экран «Что-то пошло не так»).

Debug-режимы (любое переключение пересоздаёт WebView): задержка регистрации хендлеров
0/1/3 с, `getSafeAreaInsets` reject / invalid (`"garbage"`), «Без хендлеров».
Поле «JS» выполняет `evaluateJavascript`, результат — в лог.

## Чек-лист ручной проверки

1. При старте прелоадер скрывается сам (пришёл `hideLoader`).
2. Тап по диплинку → в логе `openDeeplink` + url, в `[web]`-консоли `[bridge] → deeplink`.
3. Внешняя ссылка открывает Safari/Chrome.
4. Поделиться → системный share sheet.
5. Вибрация на тапах (на эмуляторе может не ощущаться — проверяем по логу).
6. Отступы: `getSafeAreaInsets` вызван, вёрстка не залезает под чёлку/home indicator.
7. Свернуть/развернуть приложение → `getSafeAreaInsets` вызывается повторно.
8. Режим «задержка 3 с» → веб уходит в fallback по таймауту, без ошибок.
9. Режим «без хендлеров» → диплинк ловится как `navigation fallback`.
