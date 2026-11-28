# Применение внешнего вида

`application.new({registry,game,appearance})` владеет исходными снимками, активным набором и собственной подпиской `item.created`. `apply(artifact)` применяет иконки, мировые спрайты и удержание к текущим/будущим предметам; варианты наследуют ближайшую известную запись атласа. Предметы, отсутствующие в новом паке, восстанавливаются.

При исключении адаптера операции откатываются в обратном порядке; результат — `nil, goerrors`. `restore()` возвращает оригиналы; `stop()` также снимает свою подписку. Чужие объекты Sprite не удаляются этим модулем.

Адаптер `game` предоставляет `list_prefabs()` (массив `{id,variant_of,...}`), `list_items()`, `read_sprites(prefab)`, `write_sprites(prefab,spec)`, `item_id(item)`, `read_holdable(item)`/`write_holdable(item,spec)`, `subscribe_created(id,callback)`/`unsubscribe_created(id)`, `report_error(err)`. Снимки принадлежат вызывающему коду; ссылки на игровые объекты сохраняются. Отсутствующий holdable возвращает nil. Имена полей snapshot соответствуют game_adapter.
