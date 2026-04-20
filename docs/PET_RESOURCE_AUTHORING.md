# 寵物資源製作指南（給企劃／美術 × Cursor AI）

版本：2026-04-18  
適用專案：`新遊戲專案`（Godot 4.x，直向 360×640）  
權威契約：仍以 `ARCHITECTURE.md` 為工程憲法；本檔只補「寵物內容資產」的落地流程與命名規則。

---

## 這份文件解決什麼

把「我畫好圖了」→「遊戲裡真的能戰鬥／能顯示」拆成可驗收的步驟，避免：

- 動畫名不一致導致 `There is no animation with name ...`
- `form_id`／檔名／資料夾不一致，導致存檔／背包／戰鬥載入對不起來
- 數值散落程式，後面無法批次調平衡

---

## 最小交付（你每次只要貼這段）

> 你可以全中文描述；**英文種族名（species slug）由 AI 產生並固定**，之後同家族都用同一個。

```text
家族定義：
- 中文種族名：毛毛蟲家族
- 英文種族名（species）：caterpillar

新增寵物（可複製多段）：
001
- 顯示名：織夢絲蟲
- 屬性：水
- 稀有度：未進化
- 模板：輔助

002
- 顯示名：彩色絲龍
- 屬性：水
- 稀有度：特殊進化
- 模板：輔助

動畫素材資料夾（每隻一個）：
- res://assets/pets/caterpillar001/idle/
- res://assets/pets/caterpillar001/attack/
- res://assets/pets/caterpillar001/skill/
- res://assets/pets/caterpillar001/happy/（可選，家園／互動用）
```

### 稀有度中文 → `PetResource.rarity`

- 未進化 → `base`
- 一階進化 → `evolved_1`
- 二階進化 → `evolved_2`
- 特殊進化 → `special`

### 屬性中文 → `PetResource.attribute`

只接受：`fire` / `water` / `wood`

---

## 檔名與路徑規格（強烈建議固定）

### `form_id`（存檔與檔案路徑的「主鍵」）

格式：

`<species>/pet_<species>_<NNN>`

例：

- `caterpillar/pet_caterpillar_001`

對應檔案：

- `res://data/pets/caterpillar/pet_caterpillar_001.tres`

### 美術素材資料夾（可讀性好，允許與 `form_id` 不同）

建議你用「種族 + 流水號」當資料夾名（例如 `caterpillar001`），**只要在交付清單寫清楚對應哪個 `form_id`** 即可。

---

## 動畫命名（戰鬥實際會播的名字）

戰鬥核心動畫名請固定使用：

- `idle`
- `attack`
- `hit`
- `death`
- `skill`（大招／主動技演出；美術資料夾仍可用 `skill/`）

家園／互動加分項（可選）：

- `happy`（或你想統一成 `home_happy` 也可以，但請先全專案一致再改）

> 重要：大招演出目前會優先找 `skill`，找不到才找 `special`（見 `PetAnimController.get_ultimate_animation_name()`）。

---

## 四種「基礎模板」（快速起量用）

這是 **起量用的起點**，不是最終平衡表。實際落地時仍應以關卡怪物曲線與戰鬥節奏回頭收斂。

### 1) 近戰坦（Melee Tank）

- `base_stats`：`hp 1200 / atk 78 / def 60 / speed 82 / crit_rate 0.05 / crit_damage 1.5`
- `normal_attack`：`range_type melee`，`coefficient 0.95`
- `skill_active`：`targeting single`，`damage_multiplier 1.15~1.35`，`cooldown_sec 16~20`

### 2) 近戰刺客（Melee Assassin）

- `hp 860 / atk 122 / def 34 / speed 116`
- 普攻：`coefficient 1.05`
- 主動：`targeting single`，`damage_multiplier 1.55~1.95`，`cooldown_sec 12~16`

### 3) 遠攻輔助（Ranged Support）

- `hp 900 / atk 72 / def 42 / speed 104`
- 普攻：`range_type ranged`，`coefficient 0.9`
- 主動：偏控場／減益（`debuff.type` 可先用 `root` / `stun` 等短控）

### 4) 遠攻傷害（Ranged DPS）

- `hp 820 / atk 114 / def 36 / speed 108`
- 普攻：`ranged`，`coefficient 1.0`
- 主動：`targeting double` 或 `area`，`damage_multiplier 1.45~1.85`，`cooldown_sec 13~17`

---

## 升星精華（同家族共用）怎麼保證

同一家族只要 `species` 相同，並讓每隻 `PetResource.star_essence_item_id` 指向同一個 `item_id`（或留空走既有推導規則），就能做到「同家族精華升星」。

實務上建議明確指定一個家族精華 item id（最不容易誤會）：

- `pet_essence_caterpillar_001`

---

## 全域調参：我方主動技冷卻倍率

目前工程提供 `battle_config.tres` → `ultimate_settings.ally_active_skill_cooldown_mul` 作為全域倍率（不逐隻改 `PetResource`）。

---

## AI（Cursor）收到素材後的產出清單（驗收用）

每一隻寵物至少會有：

- `SpriteFrames`：`res://data/pets/<species>/pet_<species>_<NNN>_frames.tres`（或等價命名，但必須唯一且可追）
- `PetResource`：`res://data/pets/<species>/pet_<species>_<NNN>.tres`
  - `sprite_frames_path` 指到上面的 frames
  - `pet_id` / `display_name` / `species` / `rarity` / `attribute` / `personality`（**模板預設**；玩家每一隻實例的真正性格在存檔 `pets.<instance_id>.personality`，同 `form_id` 可多隻各異，進化後沿用）
  - `base_stats` / `normal_attack` / `skill_active`（先可玩，特效可後補）

可選（看需求）：

- 註冊到某關卡掉落／商店配方／圖鑑 UI（那是另一張工單）

---

## 美術匯出建議（避免後面踩雷）

- **檔名排序**：`001.png`、`002.png`…（或固定寬度的數字排序），避免 `1/10/2` 混排造成播放順序飄
- **去背一致**：全序列同一裁切規則；腳點（地貼）盡量一致
- **每隻角色一份 `SpriteFrames`**：不要多隻共用同一 `.tres`（避免改 A 影響 B）

---

## 跟 `ARCHITECTURE.md` 的關係（工程鐵則提醒）

- 數值與技能描述：**以 Resource（`.tres`）為唯一真相**，不要寫特例 `if pet_id == ...`
- 動畫名：**不要**在 `.tscn` 硬序列化 `animation = &"..."` 綁死可替換角色（見 `ARCHITECTURE.md` §F-1）
