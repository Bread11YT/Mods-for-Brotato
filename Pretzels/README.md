# Pretzels / Крендельки (Brotato Mod)

Мод от **bread11** для **Brotato v1.2+**, добавляющий метательное оружие **«Крендельки»** (`Pretzels`) на 4 тира с механикой бумеранга: кренделёк пролетает сквозь врагов, возвращается к игроку и **наносит урон ещё раз на обратном пути**.

<p>
  <img src="./preview.png" width="180" alt="Pretzels Preview" />
  <img src="./mods-unpacked/bread11-Pretzels/weapons/pretzels/pretzel_icon.png" width="96" alt="Pretzels Icon" />
  <img src="./mods-unpacked/bread11-Pretzels/weapons/pretzels/pretzel.png" width="100" alt="Pretzels Held Sprite" />
</p>

- **Steam Workshop:** https://steamcommunity.com/sharedfiles/filedetails/?id=3855007232
- **ID мода:** `bread11-Pretzels`
- **ID оружия:** `weapon_pretzel` (`weapon_pretzel_1` .. `weapon_pretzel_4`)
- **Тип:** Дальнее / метательное (`Ranged`, механика бумеранга)
- **Классы:** Примитивное (`Primitive`) + Поддержка (`Support`)
- **Масштабирование урона:** Дальний урон (`Ranged Damage`) + Урожай (`Harvesting`)

## Характеристики по тирам / Tier Stats

| Тир / Tier | Цена / Price | Снаряды / Projectiles | Урон / Damage | Масштабирование / Scaling | Крит / Crit | Дальность / Range |
|---|---|---|---|---|---|---|
| Tier 1 | `14` | `1` | `10` | `50%` Дальний + `15%` Урожай | `5% (x1.75)` | `300` |
| Tier 2 | `29` | `1` | `15` | `60%` Дальний + `20%` Урожай | `7% (x1.75)` | `325` |
| Tier 3 | `56` | `2` | `14 x2` | `70%` Дальний + `25%` Урожай | `9% (x2.0)` | `350` |
| Tier 4 | `108` | `2` | `20 x2` | `80%` Дальний + `30%` Урожай | `12% (x2.0)` | `375` |

## Сборка архива (`.zip`)

```powershell
powershell -ExecutionPolicy Bypass -File .\build.ps1
```
