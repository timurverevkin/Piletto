import Foundation
import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case english = "en"
    case russian = "ru"

    var id: String { rawValue }

    var locale: Locale {
        Locale(identifier: rawValue)
    }

    var displayName: String {
        switch self {
        case .english: "English"
        case .russian: "Русский"
        }
    }
}

enum L10n {
    static func t(_ key: String, language: AppLanguage? = nil) -> String {
        let lang = language ?? currentLanguage
        if let value = table[key]?[lang] {
            return value
        }
        return table[key]?[.english] ?? key
    }

    /// Alias used by services that create default data.
    static func string(_ key: String, language: AppLanguage? = nil) -> String {
        t(key, language: language)
    }

    static var currentLanguage: AppLanguage {
        if let raw = UserDefaults.standard.string(forKey: AppStorageKey.appLanguage),
           let language = AppLanguage(rawValue: raw) {
            return language
        }
        return .english
    }

    static func setLanguage(_ language: AppLanguage) {
        UserDefaults.standard.set(language.rawValue, forKey: AppStorageKey.appLanguage)
        UserDefaults.standard.set(true, forKey: AppStorageKey.hasChosenLanguage)
    }

    private static let table: [String: [AppLanguage: String]] = [
        "sample": [.english: "Sample", .russian: "Пипетка"],
        "sampling": [.english: "Sampling…", .russian: "Забор цвета…"],
        "color_panel": [.english: "Color Panel", .russian: "Панель цветов"],
        "add_color": [.english: "Add Color", .russian: "Добавить цвет"],
        "last_sampled": [.english: "Last sampled", .russian: "Последний цвет"],
        "copied": [.english: "Copied", .russian: "Скопировано"],
        "default_palette": [.english: "Main", .russian: "Основная"],
        "new_palette": [.english: "New Palette", .russian: "Новая палитра"],
        "palette_name": [.english: "Palette Name", .russian: "Название палитры"],
        "create": [.english: "Create", .russian: "Создать"],
        "cancel": [.english: "Cancel", .russian: "Отмена"],
        "empty_swatches_title": [.english: "No swatches yet", .russian: "Пока нет образцов"],
        "empty_swatches_body": [
            .english: "Sample a color or pick one in the color panel.",
            .russian: "Возьмите цвет пипеткой или выберите в панели цветов."
        ],
        "rename": [.english: "Rename", .russian: "Переименовать"],
        "delete": [.english: "Delete", .russian: "Удалить"],
        "delete_palette_title": [.english: "Delete “%@”?", .russian: "Удалить «%@»?"],
        "delete_palette_body": [
            .english: "%lld swatches will be removed.",
            .russian: "Будет удалено %lld образцов."
        ],
        "delete_palette": [.english: "Delete Palette", .russian: "Удалить палитру"],
        "keep_palette": [.english: "Keep Palette", .russian: "Оставить"],
        "swatch_name": [.english: "Swatch Name", .russian: "Название образца"],
        "save": [.english: "Save", .russian: "Сохранить"],
        "settings": [.english: "Settings", .russian: "Настройки"],
        "keyboard_shortcut": [.english: "Keyboard Shortcut", .russian: "Сочетание клавиш"],
        "keyboard_shortcut_help": [
            .english: "Samples a color from anywhere on screen.",
            .russian: "Берёт цвет с любой точки экрана."
        ],
        "default_copy_format": [.english: "Default Copy Format", .russian: "Формат копирования"],
        "open_at_login": [.english: "Open at Login", .russian: "Открывать при входе"],
        "open_at_login_help": [
            .english: "Start Piletto automatically when you log in.",
            .russian: "Запускать Piletto автоматически при входе в систему."
        ],
        "hide_from_dock": [.english: "Hide from Dock", .russian: "Скрыть из Dock"],
        "hide_from_dock_help": [
            .english: "Keep Piletto in the menu bar only. Open the library from the eyedropper icon.",
            .russian: "Оставить Piletto только в строке меню. Библиотеку открывайте из иконки пипетки."
        ],
        "language": [.english: "Language", .russian: "Язык"],
        "quit": [.english: "Quit Piletto", .russian: "Завершить Piletto"],
        "format_hex": [.english: "HEX", .russian: "HEX"],
        "format_rgb": [.english: "RGB", .russian: "RGB"],
        "format_hsb": [.english: "HSB", .russian: "HSB"],
        "format_hsl": [.english: "HSL", .russian: "HSL"],
        "format_cmyk": [.english: "CMYK", .russian: "CMYK"],
        "format_lab": [.english: "LAB", .russian: "LAB"],
        "copy_hex": [.english: "Copy HEX", .russian: "Копировать HEX"],
        "copy_rgb": [.english: "Copy RGB", .russian: "Копировать RGB"],
        "copy_hsb": [.english: "Copy HSB", .russian: "Копировать HSB"],
        "copy_hsl": [.english: "Copy HSL", .russian: "Копировать HSL"],
        "copy_cmyk": [.english: "Copy CMYK", .russian: "Копировать CMYK"],
        "copy_lab": [.english: "Copy LAB", .russian: "Копировать LAB"],
        "palettes": [.english: "Palettes", .russian: "Палитры"],
        "swatches": [.english: "Swatches", .russian: "Образцы"],
        "codes": [.english: "Codes", .russian: "Коды"],
        "choose_language": [.english: "Choose a language", .russian: "Выберите язык"],
        "open_library": [.english: "Open Library", .russian: "Открыть библиотеку"],
        "library": [.english: "Library", .russian: "Библиотека"],
        "show_in_finder": [.english: "Show in Finder", .russian: "Открыть в Finder"],
        "reload": [.english: "Reload", .russian: "Обновить"],
        "library_folder_help": [
            .english: "Stored in Documents/Piletto",
            .russian: "Хранится в Documents/Piletto"
        ],
        "add_to_library": [.english: "Saved to library", .russian: "Сохранено в библиотеку"],
        "all_colors": [.english: "All Colors", .russian: "Все цвета"],
        "recent": [.english: "Recent", .russian: "Недавние"],
        "search_colors": [.english: "Search colors", .russian: "Поиск цветов"],
        "drag_to_add": [
            .english: "Drag or paste a color or image",
            .russian: "Перетащите или вставьте цвет или изображение"
        ],
        "working_palette": [.english: "Working palette", .russian: "Рабочая палитра"],
        "updated_prefix": [.english: "Updated", .russian: "Изменено"],
        "captured": [.english: "Captured", .russian: "Захвачено"],
        "source": [.english: "Source", .russian: "Источник"],
        "notes": [.english: "Notes", .russian: "Заметки"],
        "notes_placeholder": [.english: "Add a note", .russian: "Добавить заметку"],
        "palette": [.english: "Palette", .russian: "Палитра"],
        "source_eyedropper": [.english: "Eyedropper", .russian: "Пипетка"],
        "source_color_panel": [.english: "Color Panel", .russian: "Панель цветов"],
        "today_at": [.english: "Today, %@", .russian: "Сегодня, %@"],
        "stats_summary": [
            .english: "%lld palettes · %lld colors",
            .russian: "%lld палитр · %lld цвета"
        ],
        "select_swatch": [
            .english: "Select a swatch",
            .russian: "Выберите образец"
        ],
        "delete_swatch": [.english: "Delete Swatch", .russian: "Удалить образец"],
        "delete_swatch_title": [.english: "Delete “%@”?", .russian: "Удалить «%@»?"],
        "keep_swatch": [.english: "Keep Swatch", .russian: "Оставить"],
        "cmyk_profile": [.english: "CMYK ICC Profile", .russian: "ICC-профиль CMYK"],
        "cmyk_profile_help": [
            .english: "ColorSync converts through the selected ICC profile. Ink limits come from the profile.",
            .russian: "ColorSync считает CMYK через выбранный ICC-профиль. Ограничение краски — из профиля."
        ],
        "cmyk_choose_profile": [
            .english: "Choose a CMYK ICC profile",
            .russian: "Выберите ICC-профиль CMYK"
        ],
        "cmyk_choose_other": [.english: "Other…", .russian: "Другой…"],
        "cmyk_ink_limit": [.english: "Ink limit (TAC)", .russian: "Лимит краски (TAC)"],
        "cmyk_ink_limit_unknown": [.english: "From profile tables", .russian: "Из таблиц профиля"],
        "association_title": [.english: "From Association", .russian: "По ассоциации"],
        "association_subtitle": [
            .english: "Type a word or sentence. Your local model builds a palette.",
            .russian: "Введите слово или фразу — локальная модель соберёт палитру."
        ],
        "association_prompt_label": [.english: "Association", .russian: "Ассоциация"],
        "association_prompt_placeholder": [
            .english: "ocean dusk, soft trust, autumn bakery…",
            .russian: "океанский закат, мягкое доверие, осенняя пекарня…"
        ],
        "association_generate": [.english: "Generate", .russian: "Сгенерировать"],
        "association_again": [.english: "Try Again", .russian: "Ещё вариант"],
        "association_save": [.english: "Save Palette", .russian: "Сохранить палитру"],
        "association_generating": [.english: "Generating palette…", .russian: "Генерирую палитру…"],
        "association_loading_model": [.english: "Loading local model…", .russian: "Загружаю локальную модель…"],
        "llm_model": [.english: "Local MLX Model", .russian: "Локальная MLX-модель"],
        "llm_model_none": [.english: "No folder selected", .russian: "Папка не выбрана"],
        "llm_model_help": [
            .english: "Choose a local MLX model folder (config.json + weights + tokenizer). Nothing is downloaded.",
            .russian: "Выберите папку локальной MLX-модели (config.json + веса + tokenizer). Ничего не скачивается."
        ],
        "llm_choose": [.english: "Choose Folder…", .russian: "Выбрать папку…"],
        "llm_change": [.english: "Change…", .russian: "Изменить…"],
        "llm_clear": [.english: "Clear", .russian: "Сбросить"],
        "llm_choose_folder_message": [
            .english: "Select a folder that contains an MLX model.",
            .russian: "Выберите папку с MLX-моделью."
        ],
        "llm_error_no_model": [
            .english: "Choose a local model folder first.",
            .russian: "Сначала выберите папку с локальной моделью."
        ],
        "llm_error_invalid_model": [
            .english: "This folder doesn’t look like an MLX model.",
            .russian: "Эта папка не похожа на MLX-модель."
        ],
        "llm_error_empty_prompt": [
            .english: "Enter a word or sentence.",
            .russian: "Введите слово или фразу."
        ],
        "llm_error_load": [
            .english: "Couldn’t load model: %@",
            .russian: "Не удалось загрузить модель: %@"
        ],
        "llm_error_generate": [
            .english: "Generation failed: %@",
            .russian: "Генерация не удалась: %@"
        ],
        "llm_error_bad_output": [
            .english: "The model didn’t return a usable palette. Try again.",
            .russian: "Модель не вернула понятную палитру. Попробуйте ещё раз."
        ],
        "source_association": [.english: "Association", .russian: "Ассоциация"],
        "source_image": [.english: "Image", .russian: "Изображение"],
        "image_palette_title": [.english: "From Image", .russian: "Из изображения"],
        "image_palette_subtitle": [
            .english: "Extract a palette from a photo or illustration.",
            .russian: "Соберите палитру из фото или иллюстрации."
        ],
        "image_palette_extracting": [
            .english: "Extracting colors…",
            .russian: "Извлекаю цвета…"
        ],
        "image_palette_save": [.english: "Save Palette", .russian: "Сохранить палитру"],
        "image_palette_add": [.english: "Add Colors", .russian: "Добавить цвета"],
        "image_palette_destination": [
            .english: "Where to save",
            .russian: "Куда сохранить"
        ],
        "image_palette_new": [
            .english: "New palette",
            .russian: "Новая палитра"
        ],
        "image_palette_new_help": [
            .english: "Create a palette named after the image",
            .russian: "Создать палитру с именем изображения"
        ],
        "image_palette_add_to": [
            .english: "Add to “%@”",
            .russian: "Добавить в «%@»"
        ],
        "image_palette_add_to_count": [
            .english: "%lld colors now",
            .russian: "Сейчас %lld цветов"
        ],
        "image_palette_strip_title": [
            .english: "Colors from an image",
            .russian: "Цвета из изображения"
        ],
        "image_palette_strip_body": [
            .english: "Drop, paste, or choose a photo — separate from sampling.",
            .russian: "Перетащите, вставьте или выберите фото — отдельно от пипетки."
        ],
        "image_palette_drop_hint": [
            .english: "Drop to extract colors",
            .russian: "Отпустите, чтобы извлечь цвета"
        ],
        "image_palette_choose": [
            .english: "From Image…",
            .russian: "Из изображения…"
        ],
        "image_palette_choose_short": [
            .english: "Choose Image…",
            .russian: "Выбрать…"
        ],
        "image_palette_add_from": [
            .english: "Add Colors from Image…",
            .russian: "Добавить цвета из изображения…"
        ],
        "image_palette_paste": [
            .english: "Paste Image",
            .russian: "Вставить изображение"
        ],
        "image_palette_clipboard_name": [
            .english: "Clipboard",
            .russian: "Буфер обмена"
        ],
        "image_palette_choose_message": [
            .english: "Choose an image to extract colors from.",
            .russian: "Выберите изображение, чтобы извлечь цвета."
        ],
        "image_palette_error_unreadable": [
            .english: "Couldn’t read that image.",
            .russian: "Не удалось прочитать изображение."
        ],
        "image_palette_error_empty": [
            .english: "No colors found in that image.",
            .russian: "В изображении не нашлось цветов."
        ],
        "image_palette_error_cancelled": [
            .english: "Cancelled.",
            .russian: "Отменено."
        ]
    ]
}

enum AppLanguageKey: EnvironmentKey {
    static let defaultValue: AppLanguage = .english
}

extension EnvironmentValues {
    var appLanguage: AppLanguage {
        get { self[AppLanguageKey.self] }
        set { self[AppLanguageKey.self] = newValue }
    }
}

/// Design tokens — soft continuous radii (macOS 26-style surfaces).
enum PilettoTheme {
    static let radius: CGFloat = 16
    static let swatchRadius: CGFloat = 14
    static let chipRadius: CGFloat = 12
    static let popoverWidth: CGFloat = 340
    static let formatLabelWidth: CGFloat = 52
}
