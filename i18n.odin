package main

import "core:os"
import "core:strings"

Lang :: enum {
	English,
	Spanish,
}

Language_Setting :: enum {
	System,
	English,
	Spanish,
}

LANGUAGE_FILE_VALUE := [Language_Setting]string {
	.System  = "system",
	.English = "en",
	.Spanish = "es",
}

Msg :: enum {
	Title,
	Engine_Running,
	Engine_Stopped,
	Output,
	Input,
	Output_Lower,
	Input_Lower,
	Refresh,
	Active,
	Activate,
	Active_Preset,
	No_Active,
	Language,
	System,
	No_Presets,
	No_Presets_Hint,
	Keys_Hint,
	Read_Error,
	Not_Running_Retry,
	Unknown_Active,
	Start,
	Starting,
	Starting_Short,
	Started,
	Start_Failed,
	Start_Exited,
	Start_Timeout,
	Load_Failed,
	Activating,
	Effects_On,
	Effects_Off,
	Effects_Off_Note,
	Effects_Failed,
	Effects_Label,
	No_Effects,
	Effects_Unreadable,
	Delete_Button,
	Delete_Title,
	Delete_Body,
	Delete_Active_Warning,
	Move_To_Trash,
	Cancel,
	Deleted,
	Delete_Failed,
	New_Button,
	Duplicate_Button,
	New_Title,
	Duplicate_Title,
	New_Hint,
	Duplicate_Hint,
	Name_Placeholder,
	Create,
	Copy_Suffix,
	Name_Empty,
	Name_Invalid,
	Name_Taken,
	Created,
	Create_Failed,
	Most_Used,
	Edit_Button,
	Editor_Title,
	Name_Label,
	Effects_Order,
	Editor_No_Effects,
	On,
	Off,
	Save,
	Saved,
	Save_Failed,
	Saved_Old_Kept,
	Changed_On_Disk,
	Open_Failed,
	Discard_Title,
	Discard_Body,
	Discard,
	Keep_Editing,
	Editor_Keys_Hint,
	Add_Effect_Button,
	Add_Effect_Title,
	Refreshed,
	Language_Saved,
	Language_Save_Failed,
}

// Enumerated array literals must list every Msg, so a missing translation fails to compile.
MESSAGES := [Lang][Msg]string {
	.English = {
		.Title                = "Presets",
		.Engine_Running       = "EasyEffects running",
		.Engine_Stopped       = "EasyEffects not running",
		.Output               = "Output",
		.Input                = "Input",
		.Output_Lower         = "output",
		.Input_Lower          = "input",
		.Refresh              = "Refresh",
		.Active               = "Active",
		.Activate             = "Activate",
		.Active_Preset        = "Active preset: %s",
		.No_Active            = "No preset is active.",
		.Language             = "Language",
		.System               = "System",
		.No_Presets           = "No %s presets yet.",
		.No_Presets_Hint      = "Presets saved in EasyEffects will show up here.",
		.Keys_Hint            = "Up/Down to choose, Enter to activate, Tab to switch, F5 to refresh",
		.Read_Error           = "Couldn't read %s presets: %v",
		.Not_Running_Retry    = "EasyEffects is not running. Start it, then try again.",
		.Unknown_Active       = "EasyEffects isn't running, so the active preset is unknown.",
		.Start                = "Start EasyEffects",
		.Starting             = "Starting EasyEffects...",
		.Starting_Short       = "Starting...",
		.Started              = "EasyEffects started.",
		.Start_Failed         = "Couldn't start EasyEffects: %v",
		.Start_Exited         = "EasyEffects closed while starting (exit code %d).",
		.Start_Timeout        = "EasyEffects didn't start. Try opening it from your app menu.",
		.Load_Failed          = "EasyEffects couldn't load \"%s\".",
		.Activating           = "Activating...",
		.Effects_On           = "Effects on",
		.Effects_Off          = "Effects off",
		.Effects_Off_Note     = "effects off",
		.Effects_Failed       = "EasyEffects couldn't switch the effects.",
		.Effects_Label        = "Effects",
		.No_Effects           = "No effects",
		.Effects_Unreadable   = "Couldn't read this preset",
		.Delete_Button        = "Delete...",
		.Delete_Title         = "Delete \"%s\"?",
		.Delete_Body          = "The preset goes to the trash. You can restore it from your file manager.",
		.Delete_Active_Warning = "It's the active preset: EasyEffects keeps using it until you activate another one.",
		.Move_To_Trash        = "Move to trash",
		.Cancel               = "Cancel",
		.Deleted              = "Moved \"%s\" to the trash.",
		.Delete_Failed        = "Couldn't move \"%s\" to the trash.",
		.New_Button           = "New preset...",
		.Duplicate_Button     = "Duplicate...",
		.New_Title            = "New preset",
		.Duplicate_Title      = "Duplicate \"%s\"",
		.New_Hint             = "It starts with no effects. Add them with Edit...",
		.Duplicate_Hint       = "A copy with the same effects and settings.",
		.Name_Placeholder     = "Name",
		.Create               = "Create",
		.Copy_Suffix          = " copy",
		.Name_Empty           = "Type a name.",
		.Name_Invalid         = "A name can't contain \"/\" or start with \".\".",
		.Name_Taken           = "A preset with this name already exists.",
		.Created              = "Created \"%s\".",
		.Create_Failed        = "Couldn't create \"%s\": %v",
		.Most_Used            = "Most used",
		.Edit_Button          = "Edit...",
		.Editor_Title         = "Edit preset",
		.Name_Label           = "Name",
		.Effects_Order        = "Effects, in processing order",
		.Editor_No_Effects    = "No effects yet. Add one with \"+ Add effect\".",
		.On                   = "On",
		.Off                  = "Off",
		.Save                 = "Save",
		.Saved                = "Saved \"%s\".",
		.Save_Failed          = "Couldn't save \"%s\": %v",
		.Saved_Old_Kept       = "Saved \"%s\", but \"%s\" couldn't be moved to the trash.",
		.Changed_On_Disk      = "\"%s\" changed on disk since you opened it. Cancel and open it again.",
		.Open_Failed          = "Couldn't read \"%s\".",
		.Discard_Title        = "Discard changes?",
		.Discard_Body         = "Your changes to \"%s\" will be lost.",
		.Discard              = "Discard",
		.Keep_Editing         = "Keep editing",
		.Editor_Keys_Hint     = "Enter to save, Esc to cancel",
		.Add_Effect_Button    = "+ Add effect",
		.Add_Effect_Title     = "Add effect",
		.Refreshed            = "Preset list refreshed.",
		.Language_Saved       = "Language saved.",
		.Language_Save_Failed = "Couldn't save the language: %v",
	},
	.Spanish = {
		.Title                = "Preajustes",
		.Engine_Running       = "EasyEffects en ejecución",
		.Engine_Stopped       = "EasyEffects detenido",
		.Output               = "Salida",
		.Input                = "Entrada",
		.Output_Lower         = "salida",
		.Input_Lower          = "entrada",
		.Refresh              = "Actualizar",
		.Active               = "Activo",
		.Activate             = "Activar",
		.Active_Preset        = "Preajuste activo: %s",
		.No_Active            = "Ningún preajuste activo.",
		.Language             = "Idioma",
		.System               = "Sistema",
		.No_Presets           = "Aún no hay preajustes de %s.",
		.No_Presets_Hint      = "Los preajustes guardados en EasyEffects aparecerán aquí.",
		.Keys_Hint            = "Arriba/Abajo: elegir · Intro: activar · Tab: cambiar · F5: actualizar",
		.Read_Error           = "No se pudieron leer los preajustes de %s: %v",
		.Not_Running_Retry    = "EasyEffects no está en ejecución. Ábrelo y vuelve a intentarlo.",
		.Unknown_Active       = "EasyEffects no está en ejecución: no se sabe qué preajuste está activo.",
		.Start                = "Iniciar EasyEffects",
		.Starting             = "Iniciando EasyEffects...",
		.Starting_Short       = "Iniciando...",
		.Started              = "EasyEffects iniciado.",
		.Start_Failed         = "No se pudo iniciar EasyEffects: %v",
		.Start_Exited         = "EasyEffects se cerró al iniciar (código %d).",
		.Start_Timeout        = "EasyEffects no se inició. Prueba a abrirlo desde el menú de aplicaciones.",
		.Load_Failed          = "EasyEffects no pudo cargar \"%s\".",
		.Activating           = "Activando...",
		.Effects_On           = "Efectos activos",
		.Effects_Off          = "Efectos apagados",
		.Effects_Off_Note     = "efectos apagados",
		.Effects_Failed       = "EasyEffects no pudo cambiar los efectos.",
		.Effects_Label        = "Efectos",
		.No_Effects           = "Sin efectos",
		.Effects_Unreadable   = "No se pudo leer este preajuste",
		.Delete_Button        = "Eliminar...",
		.Delete_Title         = "¿Eliminar \"%s\"?",
		.Delete_Body          = "El preajuste va a la papelera. Puedes restaurarlo desde tu gestor de archivos.",
		.Delete_Active_Warning = "Es el preajuste activo: EasyEffects lo sigue usando hasta que actives otro.",
		.Move_To_Trash        = "Mover a la papelera",
		.Cancel               = "Cancelar",
		.Deleted              = "\"%s\" se movió a la papelera.",
		.Delete_Failed        = "No se pudo mover \"%s\" a la papelera.",
		.New_Button           = "Nuevo preajuste...",
		.Duplicate_Button     = "Duplicar...",
		.New_Title            = "Nuevo preajuste",
		.Duplicate_Title      = "Duplicar \"%s\"",
		.New_Hint             = "Empieza sin efectos. Añádelos con Editar...",
		.Duplicate_Hint       = "Una copia con los mismos efectos y ajustes.",
		.Name_Placeholder     = "Nombre",
		.Create               = "Crear",
		.Copy_Suffix          = " copia",
		.Name_Empty           = "Escribe un nombre.",
		.Name_Invalid         = "Un nombre no puede contener \"/\" ni empezar por \".\".",
		.Name_Taken           = "Ya existe un preajuste con este nombre.",
		.Created              = "\"%s\" creado.",
		.Create_Failed        = "No se pudo crear \"%s\": %v",
		.Most_Used            = "Más usados",
		.Edit_Button          = "Editar...",
		.Editor_Title         = "Editar preajuste",
		.Name_Label           = "Nombre",
		.Effects_Order        = "Efectos, en orden de procesamiento",
		.Editor_No_Effects    = "Aún no hay efectos. Añade uno con \"+ Añadir efecto\".",
		.On                   = "Activo",
		.Off                  = "Apagado",
		.Save                 = "Guardar",
		.Saved                = "\"%s\" guardado.",
		.Save_Failed          = "No se pudo guardar \"%s\": %v",
		.Saved_Old_Kept       = "\"%s\" guardado, pero \"%s\" no se pudo mover a la papelera.",
		.Changed_On_Disk      = "\"%s\" cambió en el disco desde que lo abriste. Cancela y vuelve a abrirlo.",
		.Open_Failed          = "No se pudo leer \"%s\".",
		.Discard_Title        = "¿Descartar los cambios?",
		.Discard_Body         = "Se perderán los cambios en \"%s\".",
		.Discard              = "Descartar",
		.Keep_Editing         = "Seguir editando",
		.Editor_Keys_Hint     = "Intro: guardar · Esc: cancelar",
		.Add_Effect_Button    = "+ Añadir efecto",
		.Add_Effect_Title     = "Añadir efecto",
		.Refreshed            = "Lista de preajustes actualizada.",
		.Language_Saved       = "Idioma guardado.",
		.Language_Save_Failed = "No se pudo guardar el idioma: %v",
	},
}

KIND_MSG := [Kind]Msg {
	.Output = .Output,
	.Input  = .Input,
}

KIND_LOWER_MSG := [Kind]Msg {
	.Output = .Output_Lower,
	.Input  = .Input_Lower,
}

language: Language_Setting
lang: Lang

tr :: proc(m: Msg) -> string {
	return MESSAGES[lang][m]
}

// Label for a setting: native language names, so they're recognizable whatever the UI language is.
language_label :: proc(s: Language_Setting) -> string {
	switch s {
	case .System:  return tr(.System)
	case .English: return "English"
	case .Spanish: return "Español"
	}
	return ""
}

set_language :: proc(s: Language_Setting) {
	language = s
	switch s {
	case .System:  lang = system_lang()
	case .English: lang = .English
	case .Spanish: lang = .Spanish
	}
}

// Same precedence gettext uses for messages; anything that isn't Spanish falls back to English.
system_lang :: proc() -> Lang {
	for key in ([]string{"LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"}) {
		value := os.get_env(key, context.temp_allocator)
		if value != "" do return lang_from_locale(value)
	}
	return .English
}

// "es_EC.UTF-8" -> Spanish. LANGUAGE can be a list ("fr:es"); its first supported entry wins.
lang_from_locale :: proc(locale: string) -> Lang {
	rest := locale
	for entry in strings.split_iterator(&rest, ":") {
		code := entry
		if i := strings.index_any(entry, "_.@"); i >= 0 do code = entry[:i]
		if code == "es" do return .Spanish
		if code == "en" do return .English
	}
	return .English
}

@(private = "file")
language_file :: proc() -> (dir, path: string, err: os.Error) {
	config := os.user_config_dir(context.temp_allocator) or_return
	dir = strings.concatenate({config, "/effects_arch"}, context.temp_allocator)
	return dir, strings.concatenate({dir, "/language"}, context.temp_allocator), nil
}

// English until the user picks another language; a missing or unreadable file means the default.
load_language :: proc() -> Language_Setting {
	_, path, err := language_file()
	if err != nil do return .English
	data, read_err := os.read_entire_file(path, context.temp_allocator)
	if read_err != nil do return .English
	value := strings.trim_space(string(data))
	for s in Language_Setting do if LANGUAGE_FILE_VALUE[s] == value do return s
	return .English
}

save_language :: proc(s: Language_Setting) -> os.Error {
	dir, path := language_file() or_return
	if err := os.make_directory_all(dir); err != nil && err != .Exist do return err
	return os.write_entire_file(path, LANGUAGE_FILE_VALUE[s])
}

// Display name of an EasyEffects effect id ("bass_enhancer"); unknown ids show as written, with
// spaces for underscores, so a new EasyEffects effect never breaks the list.
effect_label :: proc(id: string) -> string {
	en, es: string
	switch id {
	case "autogain":             en, es = "Autogain", "Ganancia automática"
	case "autotune":             en, es = "Autotune", "Afinación automática"
	case "crosstalk_canceller":  en, es = "Crosstalk Canceller", "Cancelador de diafonía"
	case "crusher":              en, es = "Crusher", "Crusher"
	case "deepfilternet":        en, es = "DeepFilterNet", "DeepFilterNet"
	case "harmonizer":           en, es = "Harmonizer", "Armonizador"
	case "midside_equalizer":    en, es = "Mid-Side Equalizer", "Ecualizador medio-lateral"
	case "voice_suppressor":     en, es = "Voice Suppressor", "Supresor de voz"
	case "bass_enhancer":        en, es = "Bass Enhancer", "Realce de graves"
	case "bass_loudness":        en, es = "Bass Loudness", "Sonoridad de graves"
	case "compressor":           en, es = "Compressor", "Compresor"
	case "convolver":            en, es = "Convolver", "Convolucionador"
	case "crossfeed":            en, es = "Crossfeed", "Crossfeed"
	case "crystalizer":          en, es = "Crystalizer", "Cristalizador"
	case "deesser":              en, es = "Deesser", "De-esser"
	case "delay":                en, es = "Delay", "Retardo"
	case "echo_canceller":       en, es = "Echo Canceller", "Cancelador de eco"
	case "equalizer":            en, es = "Equalizer", "Ecualizador"
	case "exciter":              en, es = "Exciter", "Excitador"
	case "expander":             en, es = "Expander", "Expansor"
	case "filter":               en, es = "Filter", "Filtro"
	case "gate":                 en, es = "Gate", "Puerta de ruido"
	case "level_meter":          en, es = "Level Meter", "Medidor de nivel"
	case "limiter":              en, es = "Limiter", "Limitador"
	case "loudness":             en, es = "Loudness", "Sonoridad"
	case "maximizer":            en, es = "Maximizer", "Maximizador"
	case "multiband_compressor": en, es = "Multiband Compressor", "Compresor multibanda"
	case "multiband_gate":       en, es = "Multiband Gate", "Puerta multibanda"
	case "pitch":                en, es = "Pitch", "Tono"
	case "reverb":               en, es = "Reverberation", "Reverberación"
	case "rnnoise":              en, es = "Noise Reduction", "Reducción de ruido"
	case "speex":                en, es = "Speex", "Speex"
	case "stereo_tools":         en, es = "Stereo Tools", "Herramientas estéreo"
	case:
		label, _ := strings.replace_all(id, "_", " ", context.temp_allocator)
		return label
	}
	return es if lang == .Spanish else en
}
