# DocHarvest

> Собирает офисные документы (Word, Excel, LibreOffice, WordCraft) со всех дисков компьютера и складывает их на флешку с сохранением структуры папок.

[![Platform](https://img.shields.io/badge/platform-Windows-blue)]()
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE)]()
[![License](https://img.shields.io/badge/license-MIT-green)]()

---

## 📖 О чём это

`DocHarvest` — PowerShell-скрипт для Windows, который решает одну задачу: **найти все офисные документы на компьютере и скопировать их на USB-флешку**, сохранив исходную структуру каталогов.

Полезно при:
- переезде на новый компьютер;
- резервном копировании перед переустановкой Windows;
- передаче рабочих документов коллеге/клиенту;
- инвентаризации: «а какие вообще документы у меня есть на дисках?».

---

## ✨ Возможности

- 🔍 **Поиск по всем локальным дискам** — `C:`, `D:`, `E:` и т.д.
- 📄 **Поддержка форматов**:
  - Microsoft Office: `.doc`, `.docx`, `.xls`, `.xlsx`
  - LibreOffice: `.odt`, `.ods`
  - WordCraft и универсальные: `.rtf`
- 🗂 **Сохранение структуры папок** — `C:\Users\Ivan\Documents\report.docx` → `E:\Documents_Backup\C\Users\Ivan\Documents\report.docx`
- ⏭ **Умный пропуск** — системные папки (`Windows`, `Program Files`, `AppData`, `$Recycle.Bin`, `node_modules`, `.git` и т.д.)
- 📊 **Прогресс-бар** — двухуровневый: сканирование дисков + копирование файлов
- 💾 **Проверка свободного места** на флешке перед копированием
- 🔁 **Защита от коллизий** — если файл с таким именем уже есть, добавляется суффикс `_1`, `_2`
- 📝 **Лог-файл** — полный журнал операций в `%USERPROFILE%\copy_docs_log_*.txt`
- 📋 **Список скопированных файлов** — отдельный `TXT` в корне флешки, отсортированный по алфавиту, с указанием источника и назначения
- 🖥 **Выбор флешки** — если подключено несколько, можно выбрать нужную

---

## 🚀 Быстрый старт

### Требования
- Windows 10 / 11
- PowerShell 5.1 или новее (встроен в Windows)
- Права администратора (для доступа к системным папкам)

### Запуск

1. Скачайте `Copy-Documents.ps1` (или клонируйте репозиторий):
   ```powershell
   git clone https://github.com/<ваш-ник>/DocHarvest.git
   cd DocHarvest
   ```

2. Откройте **PowerShell от имени администратора**.

3. Разрешите выполнение скриптов в текущей сессии:
   ```powershell
   Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
   ```

4. Запустите:
   ```powershell
   & ".\Copy-Documents.ps1"
   ```

### Альтернативный запуск (без изменения политики)

```powershell
powershell.exe -ExecutionPolicy Bypass -File ".\Copy-Documents.ps1"
```

> ⚠️ **Важно:** файл скрипта должен быть сохранён в **UTF-8 с BOM**. Иначе PowerShell 5.1 неправильно прочитает русский текст и выдаст `Непредвиденная лексема`. Подробнее — в разделе [Troubleshooting](#-troubleshooting).

---

## ⚙️ Настройки

Все параметры — в начале скрипта, в блоке `# ==== НАСТРОЙКИ ====`:

| Переменная | По умолчанию | Что делает |
|---|---|---|
| `$Extensions` | `.doc, .docx, .xls, .xlsx, .odt, .ods, .rtf` | Какие расширения искать |
| `$DestFolder` | `Documents_Backup` | Имя папки на флешке |
| `$CreateEmptyDirs` | `$false` | Создавать ли пустые папки на флешке |
| `$SkipFolders` | `Windows, Program Files, ...` | Какие папки пропускать |

---

## 📂 Что получится на флешке

```
E:\
├── Documents_Backup\
│   ├── C\
│   │   └── Users\
│   │       └── Ilya\
│   │           ├── Documents\
│   │           │   └── contract.docx
│   │           └── Desktop\
│   │               └── notes.odt
│   └── D\
│       └── Work\
│           └── 2025\
│               └── report.xlsx
└── copied_files_20251210_143022.txt
```

Файл `copied_files_*.txt` в корне флешки:
```
Список скопированных файлов
Дата: 2025-12-10 14:30:22
Всего файлов: 3
============================================================

contract.docx
    Источник: C:\Users\Ilya\Documents\contract.docx
    Куда:     E:\Documents_Backup\C\Users\Ilya\Documents\contract.docx
...
```

---

## 🐛 Troubleshooting

### `Непредвиденная лексема "Р‘ РёР· {3} Р“Р‘"` / кракозябры
Скрипт сохранён в UTF-8 **без BOM**, а PowerShell 5.1 ждёт UTF-8 **с BOM** для не-ASCII символов.
Решение — перекодировать файл:
```powershell
$path = ".\Copy-Documents.ps1"
$content = Get-Content -LiteralPath $path -Raw -Encoding UTF8
[System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding $true))
```

### `Амперсанд (&) не разрешен`
Команды в PowerShell разделяются `;`, а не `&`. Правильно:
```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass; & ".\Copy-Documents.ps1"
```

### `#Requires -RunAsAdministrator` не даёт запустить
Откройте PowerShell через **правый клик → «Запуск от имени администратора»**.

### Флешка не найдена
- Убедитесь, что она отформатирована в FAT32 / exFAT / NTFS.
- Проверьте, что диск определяется как «Съёмный» (`DriveType = 2`), а не как «Локальный».

---

## 🗺 Roadmap

- [ ] Версия на Rust с GUI (компилируется в один `.exe`, работает без PowerShell)
- [ ] Инкрементальное копирование (пропуск уже скопированных файлов)
- [ ] Проверка хешей после копирования
- [ ] Фильтр по дате изменения (`--since 30d`)
- [ ] Фильтр по размеру (`--max-size 100MB`)
- [ ] Конфигурационный файл `config.json` вместо правки скрипта

---

## 🤝 Вклад

PR и issue приветствуются. Если нашли баг — приложите:
1. Версию Windows и PowerShell (`$PSVersionTable`).
2. Полный текст ошибки.
3. Строку скрипта, на которой падает.

---

## 📄 Лицензия

MIT — делайте что хотите, только сохраните упоминание автора.

---

## 🙏 Благодарности

Скрипт вырос из практической задачи «перенести документы на новую машину без потери структуры». Спасибо всем, кто тестировал и присылал баг-репорты.
