# Оформление меню: native-проверка 28.11.2026

Production `42a2bf3`, Barotrauma 1.15.33.2, LuaCs 1.0.121. Собственный runtime, C# Enabled, sandbox включён. Вход через настоящий Esc и callback кнопки. JSON с Rect, цветами, состояниями и SHA-256 PNG: [ui-polish.json](ui-polish.json).

| Проверка после Native Draw | 1280×720 RU | 1920×1080 EN |
| --- | --- | --- |
| Высота кнопки Esc | 34 px | 44 px |
| Зазор Rect подсказки под образцами | 10 px | 12 px |
| Зазор до начала текста подсказки | 13 px | 16,25 px |
| GUI.Scale | 0,6667 | 1 |

Цвет кнопки Esc — RGBA 113/145/65/255, текст 235/234/189/255. Native-цвета строки: hover 67/92/43/255, selected 81/106/50/255. Штатный `GUIListBox.Select(0)` дал `SelectedComponent == row` и `State=Selected`. Hover снят временным prefix только для нужного `GUIFrame.Draw`: внутри Draw подтверждён `State=Hover` (RU 131, EN 140 вызовов), окно оставалось открытым. Это проверка отрисовки состояния, не проверка попадания указателя. После кадра хук снят. Между кадрами список штатно возвращает State=None.

Просмотренные итоговые PNG, пути относительно `Temp/medical-icons-dev21`:

- RU Esc: `DevIpc/5a761f5a472e43918f2eab927fc1dd2f.png`.
- RU hover/подсказка: `DevIpc/95e76437007544bc94b52fe35df27b98.png`.
- EN Esc: `DevIpc/e8983c4720b14872bb6bfdf2c73c6839.png`.
- EN selected: `DevIpc/ad0fe9ae082548ad8e1c5cf7147ffcc5.png`.
- EN hover/подсказка: `DevIpc/177a1dad94f6435294a47424c4f09c8f.png`.

Собственный процесс завершён штатным Game.Exit (`fc86d195fbda4072bdc0a0c587cd53e5`), runtime оставлен 1280×720 RU, Enabled, sandbox включён, savepath пустой. Проверка использовала существующий C# стенд; Python CLI и production-файлы этим исполнителем не менялись. Новая Lua-probe прошла StyLua и Selene 0/0/0.
