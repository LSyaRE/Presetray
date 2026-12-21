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
	Settings_Button,
	Settings_Title,
	Settings_Hint,
	Defaults,
	Done,
	Autoload_Button,
	Autoload_Title,
	Autoload_Hint,
	No_Devices,
	No_Rule,
	No_Port,
	Not_Connected,
	Preset_Missing,
	Rule_Picker_Title,
	Rule_Saved,
	Rule_Removed,
	Rule_Failed,
	Devices_Failed,
	Autoload_Keys_Hint,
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
		.Settings_Button      = "Settings...",
		.Settings_Title       = "%s settings",
		.Settings_Hint        = "Saved with the preset; you'll hear them after Save.",
		.Defaults             = "Defaults",
		.Done                 = "Done",
		.Autoload_Button      = "Autoload...",
		.Autoload_Title       = "Autoload",
		.Autoload_Hint        = "EasyEffects loads the chosen preset when a device starts playing through that port.",
		.No_Devices           = "No devices found.",
		.No_Rule              = "No rule",
		.No_Port              = "No port",
		.Not_Connected        = "not connected",
		.Preset_Missing       = "Missing: %s",
		.Rule_Picker_Title    = "Preset for %s",
		.Rule_Saved           = "%s now loads \"%s\".",
		.Rule_Removed         = "Removed the rule for %s.",
		.Rule_Failed          = "Couldn't change the rule for %s.",
		.Devices_Failed       = "Couldn't list the devices (is pactl installed?).",
		.Autoload_Keys_Hint   = "Tab to switch, F5 to refresh, Esc to go back",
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
		.Settings_Button      = "Ajustes...",
		.Settings_Title       = "Ajustes de %s",
		.Settings_Hint        = "Se guardan con el preajuste; los oirás después de Guardar.",
		.Defaults             = "Predeterminados",
		.Done                 = "Listo",
		.Autoload_Button      = "Carga automática...",
		.Autoload_Title       = "Carga automática",
		.Autoload_Hint        = "EasyEffects carga el preajuste elegido cuando un dispositivo empieza a sonar por ese puerto.",
		.No_Devices           = "No se encontraron dispositivos.",
		.No_Rule              = "Sin regla",
		.No_Port              = "Sin puerto",
		.Not_Connected        = "no conectado",
		.Preset_Missing       = "Falta: %s",
		.Rule_Picker_Title    = "Preajuste para %s",
		.Rule_Saved           = "%s ahora carga \"%s\".",
		.Rule_Removed         = "Se quitó la regla de %s.",
		.Rule_Failed          = "No se pudo cambiar la regla de %s.",
		.Devices_Failed       = "No se pudieron listar los dispositivos (¿está instalado pactl?).",
		.Autoload_Keys_Hint   = "Tab: cambiar · F5: actualizar · Esc: volver",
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

// Display name of a preset setting key ("input-gain"). Covers every key in EFFECT_PARAMS; a key added
// there without a case here shows as written.
param_label :: proc(key: string) -> string {
	en, es: string
	switch key {
	case "adaptive-intensity": en, es = "Adaptive intensity", "Intensidad adaptativa"
	case "alr": en, es = "Automatic level", "Nivel automático"
	case "alr-attack": en, es = "Level attack", "Ataque del nivel"
	case "alr-knee": en, es = "Level knee", "Rodilla del nivel"
	case "alr-knee-smooth": en, es = "Level knee smoothing", "Suavizado de la rodilla"
	case "alr-release": en, es = "Level release", "Liberación del nivel"
	case "amount": en, es = "Amount", "Cantidad"
	case "anti-alias": en, es = "Anti alias", "Antialias"
	case "anti-aliasing": en, es = "Anti aliasing", "Antialiasing"
	case "attack": en, es = "Attack", "Ataque"
	case "attenuation-limit": en, es = "Attenuation limit", "Límite de atenuación"
	case "autogain": en, es = "Autogain", "Ganancia automática"
	case "balance": en, es = "Balance", "Balance"
	case "balance-in": en, es = "Balance in", "Balance de entrada"
	case "balance-out": en, es = "Balance out", "Balance de salida"
	case "bass-cut": en, es = "Bass cut", "Corte de graves"
	case "bend-range": en, es = "Bend range", "Rango de inflexión"
	case "bias": en, es = "Bias", "Sesgo"
	case "bit-reduction": en, es = "Bit reduction", "Reducción de bits"
	case "blend": en, es = "Blend", "Mezcla"
	case "boost-amount": en, es = "Boost amount", "Cantidad de realce"
	case "boost-threshold": en, es = "Boost threshold", "Umbral de realce"
	case "ceil": en, es = "Ceiling", "Techo"
	case "ceil-active": en, es = "Ceiling on", "Techo activo"
	case "centimeters-l": en, es = "Centimeters left", "Centímetros izquierda"
	case "centimeters-r": en, es = "Centimeters right", "Centímetros derecha"
	case "cents": en, es = "Cents", "Centésimas"
	case "channel-filter": en, es = "Channel filter", "Filtro de canal"
	case "chord": en, es = "Chord", "Acorde"
	case "chord-mode": en, es = "Chord mode", "Modo acorde"
	case "clipping": en, es = "Clipping", "Recorte"
	case "clipping-range": en, es = "Clipping range", "Rango de recorte"
	case "compensate": en, es = "Compensate", "Compensar"
	case "correction": en, es = "Correction", "Corrección"
	case "correlation": en, es = "Correlation", "Correlación"
	case "curve-threshold": en, es = "Curve threshold", "Umbral de la curva"
	case "curve-zone": en, es = "Curve zone", "Zona de la curva"
	case "dc": en, es = "DC offset", "Desplazamiento DC"
	case "decay-db": en, es = "Decay (dB)", "Caída (dB)"
	case "decay-time": en, es = "Decay time", "Tiempo de caída"
	case "delay": en, es = "Delay", "Retardo"
	case "delay-us": en, es = "Delay (microseconds)", "Retardo (microsegundos)"
	case "diffusion": en, es = "Diffusion", "Difusión"
	case "dry": en, es = "Dry", "Seco"
	case "dry-l": en, es = "Dry left", "Seco izquierda"
	case "dry-r": en, es = "Dry right", "Seco derecha"
	case "dry-wet": en, es = "Dry/wet", "Seco/procesado"
	case "dry-wet-balance": en, es = "Dry/wet balance", "Balance seco/procesado"
	case "enable-agc": en, es = "Automatic gain control", "Control automático de ganancia"
	case "enable-denoise": en, es = "Noise reduction", "Reducción de ruido"
	case "enable-dereverb": en, es = "Reverb reduction", "Reducción de reverberación"
	case "enable-vad": en, es = "Voice activity detection", "Detección de voz"
	case "f1-freq": en, es = "Filter 1 frequency", "Frecuencia del filtro 1"
	case "f1-level": en, es = "Filter 1 level", "Nivel del filtro 1"
	case "f2-freq": en, es = "Filter 2 frequency", "Frecuencia del filtro 2"
	case "f2-level": en, es = "Filter 2 level", "Nivel del filtro 2"
	case "f2-q": en, es = "Filter 2 Q", "Q del filtro 2"
	case "fast-mode": en, es = "Fast mode", "Modo rápido"
	case "fcut": en, es = "Cutoff frequency", "Frecuencia de corte"
	case "feed": en, es = "Feed", "Alimentación"
	case "filter": en, es = "Filter", "Filtro"
	case "fixed-quantum": en, es = "Fixed quantum", "Cuanto fijo"
	case "floor": en, es = "Floor", "Suelo"
	case "floor-active": en, es = "Floor on", "Suelo activo"
	case "force-silence": en, es = "Force silence", "Forzar silencio"
	case "freq-end": en, es = "End frequency", "Frecuencia final"
	case "freq-start": en, es = "Start frequency", "Frecuencia inicial"
	case "frequency": en, es = "Frequency", "Frecuencia"
	case "gain": en, es = "Gain", "Ganancia"
	case "gain-boost": en, es = "Gain boost", "Realce de ganancia"
	case "gain-left": en, es = "Gain left", "Ganancia izquierda"
	case "gain-right": en, es = "Gain right", "Ganancia derecha"
	case "harmonics": en, es = "Harmonics", "Armónicos"
	case "hf-damp": en, es = "High-frequency damping", "Amortiguación de agudos"
	case "hold": en, es = "Hold", "Retención"
	case "hpf-frequency": en, es = "High-pass frequency", "Frecuencia del paso alto"
	case "hysteresis": en, es = "Hysteresis", "Histéresis"
	case "hysteresis-threshold": en, es = "Hysteresis threshold", "Umbral de histéresis"
	case "hysteresis-zone": en, es = "Hysteresis zone", "Zona de histéresis"
	case "input-gain": en, es = "Input gain", "Ganancia de entrada"
	case "input-to-link": en, es = "Input to link", "Entrada a enlace"
	case "input-to-sidechain": en, es = "Input to sidechain", "Entrada a sidechain"
	case "interval-left": en, es = "Interval left", "Intervalo izquierda"
	case "interval-right": en, es = "Interval right", "Intervalo derecha"
	case "invert-phase-l": en, es = "Invert left phase", "Invertir fase izquierda"
	case "invert-phase-r": en, es = "Invert right phase", "Invertir fase derecha"
	case "inverted-mode": en, es = "Inverted mode", "Modo invertido"
	case "ir-width": en, es = "Impulse width", "Ancho del impulso"
	case "knee": en, es = "Knee", "Rodilla"
	case "laxity": en, es = "Laxity", "Laxitud"
	case "lfo-active": en, es = "LFO on", "LFO activo"
	case "lfo-range": en, es = "LFO range", "Rango del LFO"
	case "lfo-rate": en, es = "LFO rate", "Velocidad del LFO"
	case "link": en, es = "Link", "Enlace"
	case "link-to-input": en, es = "Link to input", "Enlace a entrada"
	case "link-to-sidechain": en, es = "Link to sidechain", "Enlace a sidechain"
	case "lookahead": en, es = "Lookahead", "Anticipación"
	case "loudness": en, es = "Loudness", "Sonoridad"
	case "lpf-frequency": en, es = "Low-pass frequency", "Frecuencia del paso bajo"
	case "makeup": en, es = "Makeup", "Ganancia de compensación"
	case "max-df-processing-threshold": en, es = "Max DF processing threshold", "Umbral máximo de proceso DF"
	case "max-erb-processing-threshold": en, es = "Max ERB processing threshold", "Umbral máximo de proceso ERB"
	case "maximum-history": en, es = "Maximum history", "Historial máximo"
	case "maximum-instantaneous-frequency": en, es = "Maximum instantaneous frequency", "Frecuencia instantánea máxima"
	case "meters-l": en, es = "Meters left", "Metros izquierda"
	case "meters-r": en, es = "Meters right", "Metros derecha"
	case "middle-level": en, es = "Middle level", "Nivel central"
	case "middle-panorama": en, es = "Middle panorama", "Panorama central"
	case "min-processing-buffer": en, es = "Min processing buffer", "Búfer mínimo de proceso"
	case "min-processing-threshold": en, es = "Min processing threshold", "Umbral mínimo de proceso"
	case "minimum-kurtosis": en, es = "Minimum kurtosis", "Curtosis mínima"
	case "mono-processing": en, es = "Mono processing", "Proceso en mono"
	case "morph": en, es = "Morph", "Transformación"
	case "mutel": en, es = "Mute left", "Silenciar izquierda"
	case "muter": en, es = "Mute right", "Silenciar derecha"
	case "noise-suppression": en, es = "Noise suppression", "Supresión de ruido"
	case "note": en, es = "Note", "Nota"
	case "note-a": en, es = "A", "La"
	case "note-a-sharp": en, es = "A#", "La#"
	case "note-b": en, es = "B", "Si"
	case "note-c": en, es = "C", "Do"
	case "note-c-sharp": en, es = "C#", "Do#"
	case "note-d": en, es = "D", "Re"
	case "note-d-sharp": en, es = "D#", "Re#"
	case "note-e": en, es = "E", "Mi"
	case "note-f": en, es = "F", "Fa"
	case "note-f-sharp": en, es = "F#", "Fa#"
	case "note-g": en, es = "G", "Sol"
	case "note-g-sharp": en, es = "G#", "Sol#"
	case "num-bands": en, es = "Number of bands", "Número de bandas"
	case "octaves": en, es = "Octaves", "Octavas"
	case "offset": en, es = "Offset", "Desplazamiento"
	case "output": en, es = "Output", "Salida"
	case "output-gain": en, es = "Output gain", "Ganancia de salida"
	case "overlap-length": en, es = "Overlap length", "Longitud de solapamiento"
	case "oversampling": en, es = "Oversampling", "Sobremuestreo"
	case "oversampling-quality": en, es = "Oversampling quality", "Calidad del sobremuestreo"
	case "phantom-center-only": en, es = "Phantom center only", "Solo centro fantasma"
	case "phase-difference": en, es = "Phase difference", "Diferencia de fase"
	case "phasel": en, es = "Invert left phase", "Invertir fase izquierda"
	case "phaser": en, es = "Invert right phase", "Invertir fase derecha"
	case "pitch-left": en, es = "Pitch left", "Tono izquierda"
	case "pitch-mid": en, es = "Pitch (mid)", "Tono (centro)"
	case "pitch-right": en, es = "Pitch right", "Tono derecha"
	case "pitch-side": en, es = "Pitch (side)", "Tono (lateral)"
	case "post-filter-beta": en, es = "Post-filter beta", "Beta del posfiltro"
	case "predelay": en, es = "Predelay", "Prerretardo"
	case "quality": en, es = "Quality", "Calidad"
	case "quick-seek": en, es = "Quick seek", "Búsqueda rápida"
	case "rate-difference": en, es = "Rate difference", "Diferencia de velocidad"
	case "ratio": en, es = "Ratio", "Proporción"
	case "reduction": en, es = "Reduction", "Reducción"
	case "release": en, es = "Release", "Liberación"
	case "release-threshold": en, es = "Release threshold", "Umbral de liberación"
	case "sample-l": en, es = "Samples left", "Muestras izquierda"
	case "sample-r": en, es = "Samples right", "Muestras derecha"
	case "sample-reduction": en, es = "Sample reduction", "Reducción de muestras"
	case "sc-level": en, es = "Sidechain level", "Nivel de sidechain"
	case "sc-listen": en, es = "Listen to sidechain", "Escuchar sidechain"
	case "scope": en, es = "Scope", "Alcance"
	case "semitones": en, es = "Semitones", "Semitonos"
	case "sequence-length": en, es = "Sequence length", "Longitud de secuencia"
	case "side-balance": en, es = "Side balance", "Balance lateral"
	case "side-level": en, es = "Side level", "Nivel lateral"
	case "sidechain-preamp": en, es = "Sidechain preamp", "Preamplificador de sidechain"
	case "sidechain-to-input": en, es = "Sidechain to input", "Sidechain a entrada"
	case "sidechain-to-link": en, es = "Sidechain to link", "Sidechain a enlace"
	case "silence-threshold": en, es = "Silence threshold", "Umbral de silencio"
	case "softclip": en, es = "Softclip", "Recorte suave"
	case "split-channels": en, es = "Split channels", "Canales separados"
	case "stereo-base": en, es = "Stereo base", "Base estéreo"
	case "stereo-link": en, es = "Stereo link", "Enlace estéreo"
	case "stereo-phase": en, es = "Stereo phase", "Fase estéreo"
	case "stereo-split": en, es = "Stereo split", "Estéreo dividido"
	case "target": en, es = "Target", "Objetivo"
	case "temperature-l": en, es = "Temperature left", "Temperatura izquierda"
	case "temperature-r": en, es = "Temperature right", "Temperatura derecha"
	case "tempo-difference": en, es = "Tempo difference", "Diferencia de tempo"
	case "threshold": en, es = "Threshold", "Umbral"
	case "time-l": en, es = "Time left", "Tiempo izquierda"
	case "time-r": en, es = "Time right", "Tiempo derecha"
	case "transition-band": en, es = "Transition band", "Banda de transición"
	case "treble-cut": en, es = "Treble cut", "Corte de agudos"
	case "tuning": en, es = "Tuning", "Afinación"
	case "use-standard-model": en, es = "Use the standard model", "Usar el modelo estándar"
	case "vad-thres": en, es = "Voice detection threshold", "Umbral de detección de voz"
	case "volume": en, es = "Volume", "Volumen"
	case "wet": en, es = "Wet", "Procesado"
	case "wet-l": en, es = "Wet left", "Procesado izquierda"
	case "wet-r": en, es = "Wet right", "Procesado derecha"
	case "width": en, es = "Width", "Anchura"
	case:
		return key
	}
	return es if lang == .Spanish else en
}
