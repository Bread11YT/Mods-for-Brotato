# Bread Crust / Хлебная корочка (Brotato Mod)

Мод от **bread11** для **Brotato v1.2+**, добавляющий предмет **Тир 1 (Обычный)** — **«Хлебная корочка»** (`Bread Crust`) с иконкой в стиле оригинальной игры.

<p>
  <img src="./preview.png" width="180" alt="Bread Crust Preview" />
  <img src="./mods-unpacked/bread11-BreadCrust/items/bread_crust/bread_crust_icon.png" width="96" alt="Bread Crust Icon" />
</p>

- **Steam Workshop:** https://steamcommunity.com/sharedfiles/filedetails/?id=3854948166
- **ID мода:** `bread11-BreadCrust`
- **ID предмета:** `item_bread_crust`

## Характеристики предмета / Item Stats

| Параметр | Значение |
|---|---|
| Тир / Tier | Tier 1 (Common / Обычный) |
| Базовая цена / Base Price | `16` |
| Макс. ОЗ / Max HP | `+3` |
| Урожай / Harvesting | `+3` |
| Скорость атаки / Attack Speed | `-3%` |

## Структура проекта

```text
BreadCrust/
├── mods-unpacked/
│   └── bread11-BreadCrust/
│       ├── manifest.json
│       ├── mod_main.gd
│       ├── extensions/singletons/item_service.gd
│       ├── items/bread_crust/
│       │   ├── bread_crust_data.tres
│       │   ├── bread_crust_effect_1.tres
│       │   ├── bread_crust_effect_2.tres
│       │   ├── bread_crust_effect_3.tres
│       │   └── bread_crust_icon.png
│       └── translations/
│           ├── bread_crust.en.tres
│           └── bread_crust.ru.tres
├── preview.png
├── bread11-BreadCrust.zip
└── build.ps1
```

## Сборка архива (`.zip`)

Для сборки `bread11-BreadCrust.zip` из исходников (с прямыми слэшами `/` внутри архива для Godot Mod Loader) выполни в PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
