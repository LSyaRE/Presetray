// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 LSyaRE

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
	Delete_Key,
	Back,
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
	Conflict_Title,
	Save_As_Copy,
	Reload,
	Saved_As_Copy,
	Value_Clamped,
	Value_Invalid,
	Keys_More,
	Band_Label,
	Eq_Split_Pending,
	Equalizer_Curve,
	Equalizer_Curve_Off,
	Read_Only,
	Eq_Keys_Hint,
	Hidden_Eq_Settings,
	Eq_Split_Note,
	Undo_Button,
	Listen_Recovered,
	Settings_Done,
	Hidden_Settings,
	Reload_Discard,
	Removed_Undo,
	Reset_Undo,
	Undone,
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
	Settings_Keys_Hint,
	Apply_Listen,
	Listening,
	Listening_Note,
	Listen_Undone,
	Listen_Needs_Engine,
	Restore_Failed,
	Discard_Listened_Body,
	Unsaved,
	Listening_Short,
	Listen_Pending,
	Kept_Note,
	Empty_Removed,
	Listen_Pending_Short,
	Help_Button,
	Help_Title,
	Help_Text,
	Current_Tag,
	In_Preset_Tag,
	Picker_Keys_Hint,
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
	Tray_More,
	Tray_Open,
	Tray_Quit,
	Tray_Autostart,
	Autostart_Failed,
	No_Tray,
	Refreshed,
	Language_Saved,
	Language_Save_Failed,
	About_Neutral,
	About_Bass_Boost,
	About_Electronic_Bass,
	About_Gentle_V,
	About_Warm,
	About_Bright,
	About_Low_Volume,
	About_Movie_Night,
	About_Spoken_Word,
	About_Gaming,
	About_Headphone_Crossfeed,
	About_Laptop_Speakers,
	About_Clear_Call,
	About_Podcast_Voice,
	About_Stream_Chat,
	About_Noisy_Room,
	Recommended_Installed,
	Recommended_Added,
	Recommended_Add_Error,
	Recommended_Flag_Error,
	Recommended_Button,
	Recommended_Title,
	Recommended_Hint,
	Recommended_Add,
	Recommended_Added_Tag,
	Recommended_Add_All,
	Recommended_Keys_Hint,
	Ask_Recommended_Title,
	Ask_Recommended_Body,
	Not_Now,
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
		.Keys_Hint            = "Up/Down: choose · Enter: activate · Tab: next control · Ctrl+Tab: Output/Input · F1: help",
		.Delete_Key           = "Del",
		.Back                 = "Back",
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
		.New_Hint             = "It starts with no effects; the editor opens next to add them.",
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
		.Changed_On_Disk      = "Something else (EasyEffects, maybe) saved \"%s\" since you opened it. Save your version as a new preset, or reload it as it is now and lose your changes. Esc goes back to editing.",
		.Conflict_Title       = "\"%s\" changed on disk",
		.Save_As_Copy         = "Save as a copy",
		.Reload               = "Reload",
		.Saved_As_Copy        = "Your changes are saved as \"%s\".",
		.Value_Clamped        = "%s is the limit for %s.",
		.Value_Invalid        = "Type a number, such as 6.5.",
		.Keys_More            = "F1: help and all keys",
		.Band_Label           = "Band %d · %s",
		.Eq_Split_Pending     = "The bands keep their current linking until you save and open the preset again.",
		.Equalizer_Curve      = "Equalizer",
		.Equalizer_Curve_Off  = "Equalizer (off in this preset)",
		.Read_Only            = "Read-only",
		.Eq_Keys_Hint         = "Left/Right: band · Up/Down: 0.5 dB (Shift: 3) · Backspace: 0 dB · Enter: type · Tab: other settings",
		.Hidden_Eq_Settings   = "Drag a bar up or down, or use the arrow keys. Band frequencies and types stay as they are.",
		.Eq_Split_Note        = "Its channels are split, so the bands (left channel shown) can only be changed in EasyEffects.",
		.Undo_Button          = "Undo",
		.Listen_Recovered     = "\"%s\" is back as it was: the app closed while you were listening to unsaved changes.",
		.Settings_Done        = "Keep",
		.Hidden_Settings      = "Its bands, modes and files aren't shown here; they stay as they are (change them in EasyEffects).",
		.Reload_Discard       = "Reload from disk",
		.Removed_Undo         = "Removed %s. Undo (Ctrl+Z) puts it back.",
		.Reset_Undo           = "%s is back to its defaults. Ctrl+Z undoes it.",
		.Undone               = "Undone.",
		.Open_Failed          = "Couldn't read \"%s\".",
		.Discard_Title        = "Discard changes?",
		.Discard_Body         = "Your changes to \"%s\" will be lost.",
		.Discard              = "Discard",
		.Keep_Editing         = "Keep editing",
		.Editor_Keys_Hint     = "Tab: next · Ins: add · Alt+Up/Down: move · Space: on/off · Del: remove · Enter: settings · Ctrl+Z: undo · Ctrl+S: save",
		.Add_Effect_Button    = "+ Add effect",
		.Add_Effect_Title     = "Add effect",
		.Settings_Button      = "Settings...",
		.Settings_Title       = "%s settings",
		.Settings_Keys_Hint   = "Up/Down: choose · Left/Right: adjust · Enter: type · Ctrl+Enter: listen · Esc: cancel",
		.Apply_Listen         = "Apply and listen",
		.Listening            = "Playing \"%s\" with your changes.",
		.Listening_Note       = "Playing in EasyEffects now, and your next changes follow. Cancel in the editor puts it back as it was.",
		.Listen_Pending       = "Your latest change isn't playing yet; it will in a moment.",
		.Kept_Note            = "Kept in this edit. Save (Ctrl+S) writes the preset.",
		.Empty_Removed        = "Moved the empty preset \"%s\" to the trash.",
		.Listen_Pending_Short = "Updating what plays...",
		.Listen_Undone        = "\"%s\" is back as it was.",
		.Listen_Needs_Engine  = "Start EasyEffects to listen to your changes.",
		.Restore_Failed       = "Couldn't put \"%s\" back as it was: %v",
		.Discard_Listened_Body = "\"%s\" goes back to how it was before Apply and listen, and EasyEffects loads what it had before.",
		.Unsaved              = "Unsaved changes",
		.Listening_Short      = "Playing · Cancel reverts",
		.Help_Button          = "Help",
		.Help_Title           = "Help",
		.Help_Text            = "Presets: pick one from the list to see its effects, then press Activate (or Enter) to load it in EasyEffects. Most used presets are one click away (Alt+1 to Alt+5). Click an effect or the equalizer curve to open its settings in the editor. Effects on/off (Ctrl+B) switches every effect off or on at once. Tab moves between controls, Ctrl+Tab between Output and Input. A crossed-out effect is switched off in that preset.\nEdit (Ctrl+E): rename a preset; add, remove, reorder and switch its effects; adjust their settings. Apply and listen (Ctrl+Enter) lets you hear a change before saving, and Cancel puts the preset back as it was. Insert adds an effect, Ctrl+Z undoes, Ctrl+S saves.\nSettings: drag a slider, press Left/Right (Shift for bigger steps) or click the value to type it. The tick under a slider is EasyEffects' default; right-click a setting (or press Backspace) to go back to it, or Ctrl+R for the whole effect. The equalizer shows its bands as bars: drag one up or down, or use Left/Right to pick a band and Up/Down to change it; the bars show ±12 dB, a band's row goes to ±36. Cancel or Esc takes back what you changed in the dialog.\nAutoload (Ctrl+L): choose the preset EasyEffects loads when sound plays through a device's port, such as headphones.\nRecommended: add Presetray's own presets; yours are never replaced.\nDeleted presets go to the trash and can be restored from your file manager. Presetray only edits EasyEffects' own files; EasyEffects still does the sound.",
		.Current_Tag          = "current",
		.In_Preset_Tag        = "in this preset",
		.Picker_Keys_Hint     = "Up/Down or a letter: choose · Enter: pick · Esc: cancel",
		.Defaults             = "Defaults",
		.Done                 = "Close",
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
		.Autoload_Keys_Hint   = "Up/Down: choose · Enter: pick a preset · Ctrl+Tab: Output/Input · Esc: back",
		.Tray_More            = "More presets...",
		.Tray_Open            = "Open Presetray",
		.Tray_Quit            = "Quit",
		.Tray_Autostart       = "Start at login",
		.Autostart_Failed     = "Couldn't change the login entry in ~/.config/autostart.",
		.No_Tray              = "No system tray found: closing the window quits the app.",
		.Refreshed            = "Preset list refreshed.",
		.Language_Saved       = "Language saved.",
		.Language_Save_Failed = "Couldn't save the language: %v",
		.About_Neutral        = "No colour: only protection against distortion",
		.About_Bass_Boost     = "Strong, deep bass",
		.About_Electronic_Bass= "Sub-bass and sparkle for electronic music",
		.About_Gentle_V       = "Fuller bass and treble for rock and pop",
		.About_Warm           = "Warm and smooth, for jazz and acoustic music",
		.About_Bright         = "More clarity and detail",
		.About_Low_Volume     = "Keeps bass and treble at low volume",
		.About_Movie_Night    = "Clear dialogue, tamer explosions",
		.About_Spoken_Word    = "Podcasts and videos: clear, even voices",
		.About_Gaming         = "Footsteps and details stand out",
		.About_Headphone_Crossfeed= "Music on headphones sounds less inside your head",
		.About_Laptop_Speakers= "Fuller sound from laptop speakers",
		.About_Clear_Call     = "Calls and meetings",
		.About_Podcast_Voice  = "Recording your voice, softer \"s\" sounds",
		.About_Stream_Chat    = "Streaming and game voice chat",
		.About_Noisy_Room     = "Strong noise removal for loud rooms",
		.Recommended_Installed= "Added Presetray's recommended presets",
		.Recommended_Added    = "Added %d presets",
		.Recommended_Add_Error= "Couldn't add the presets: %v",
		.Recommended_Flag_Error= "Couldn't save your answer: %v",
		.Recommended_Button   = "Recommended...",
		.Recommended_Title    = "Recommended presets",
		.Recommended_Hint     = "Presets tuned by Presetray. Adding one never replaces a preset you already have.",
		.Recommended_Add      = "Add",
		.Recommended_Added_Tag= "Added",
		.Recommended_Add_All  = "Add all",
		.Recommended_Keys_Hint= "Up/Down: choose · Enter: add · Ctrl+Tab: Output/Input · Esc: back",
		.Ask_Recommended_Title= "Add the recommended presets?",
		.Ask_Recommended_Body = "Presetray comes with presets for music, films, games and your microphone. They are added next to yours; none of yours is changed. You can also add them later from Recommended.",
		.Not_Now              = "Not now",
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
		.Keys_Hint            = "Arriba/Abajo: elegir · Intro: activar · Tab: siguiente control · Ctrl+Tab: Salida/Entrada · F1: ayuda",
		.Delete_Key           = "Supr",
		.Back                 = "Volver",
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
		.New_Hint             = "Empieza sin efectos; luego se abre el editor para añadirlos.",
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
		.On                   = "Encendido",
		.Off                  = "Apagado",
		.Save                 = "Guardar",
		.Saved                = "\"%s\" guardado.",
		.Save_Failed          = "No se pudo guardar \"%s\": %v",
		.Saved_Old_Kept       = "\"%s\" guardado, pero \"%s\" no se pudo mover a la papelera.",
		.Changed_On_Disk      = "Algo (quizá EasyEffects) guardó \"%s\" desde que lo abriste. Guarda tu versión como un preajuste nuevo, o vuelve a cargarlo como está ahora y pierde tus cambios. Esc vuelve a la edición.",
		.Conflict_Title       = "\"%s\" cambió en el disco",
		.Save_As_Copy         = "Guardar como copia",
		.Reload               = "Volver a cargar",
		.Saved_As_Copy        = "Tus cambios se guardaron como \"%s\".",
		.Value_Clamped        = "%s es el límite para %s.",
		.Value_Invalid        = "Escribe un número, como 6,5.",
		.Keys_More            = "F1: ayuda y todas las teclas",
		.Band_Label           = "Banda %d · %s",
		.Eq_Split_Pending     = "Las bandas mantienen su enlace actual hasta que guardes y vuelvas a abrir el preajuste.",
		.Equalizer_Curve      = "Ecualizador",
		.Equalizer_Curve_Off  = "Ecualizador (apagado en este preajuste)",
		.Read_Only            = "Solo lectura",
		.Eq_Keys_Hint         = "Izq./Der.: banda · Arriba/Abajo: 0,5 dB (Mayús: 3) · Retroceso: 0 dB · Intro: escribir · Tab: otros ajustes",
		.Hidden_Eq_Settings   = "Arrastra una barra hacia arriba o abajo, o usa las teclas de flecha. Las frecuencias y tipos de banda se quedan como están.",
		.Eq_Split_Note        = "Sus canales están separados, así que las bandas (se muestra el izquierdo) solo se cambian en EasyEffects.",
		.Undo_Button          = "Deshacer",
		.Listen_Recovered     = "\"%s\" volvió a como estaba: la app se cerró mientras escuchabas cambios sin guardar.",
		.Settings_Done        = "Mantener",
		.Hidden_Settings      = "Sus bandas, modos y archivos no se muestran aquí; se quedan como están (cámbialos en EasyEffects).",
		.Reload_Discard       = "Recargar del disco",
		.Removed_Undo         = "Se quitó %s. Deshacer (Ctrl+Z) lo devuelve.",
		.Reset_Undo           = "%s volvió a sus valores por defecto. Ctrl+Z lo deshace.",
		.Undone               = "Deshecho.",
		.Open_Failed          = "No se pudo leer \"%s\".",
		.Discard_Title        = "¿Descartar los cambios?",
		.Discard_Body         = "Se perderán los cambios en \"%s\".",
		.Discard              = "Descartar",
		.Keep_Editing         = "Seguir editando",
		.Editor_Keys_Hint     = "Tab: siguiente · Insert: añadir · Alt+flechas: mover · Espacio: encender/apagar · Supr: quitar · Intro: ajustes · Ctrl+Z: deshacer · Ctrl+S: guardar",
		.Add_Effect_Button    = "+ Añadir efecto",
		.Add_Effect_Title     = "Añadir efecto",
		.Settings_Button      = "Ajustes...",
		.Settings_Title       = "Ajustes de %s",
		.Settings_Keys_Hint   = "Arriba/Abajo: elegir · Izq./Der.: ajustar · Intro: escribir · Ctrl+Intro: oír · Esc: cancelar",
		.Apply_Listen         = "Aplicar y escuchar",
		.Listening            = "Sonando \"%s\" con tus cambios.",
		.Listening_Note       = "Ya suena en EasyEffects, y tus próximos cambios también. Cancelar en el editor lo deja como estaba.",
		.Listen_Pending       = "Tu último cambio aún no suena; sonará enseguida.",
		.Kept_Note            = "Guardado en esta edición. Guardar (Ctrl+S) escribe el preajuste.",
		.Empty_Removed        = "El preajuste vacío \"%s\" se movió a la papelera.",
		.Listen_Pending_Short = "Actualizando lo que suena...",
		.Listen_Undone        = "\"%s\" ha vuelto a como estaba.",
		.Listen_Needs_Engine  = "Inicia EasyEffects para escuchar tus cambios.",
		.Restore_Failed       = "No se pudo dejar \"%s\" como estaba: %v",
		.Discard_Listened_Body = "\"%s\" vuelve a como estaba antes de Aplicar y escuchar, y EasyEffects carga lo que tenía antes.",
		.Unsaved              = "Cambios sin guardar",
		.Listening_Short      = "Sonando · Cancelar revierte",
		.Help_Button          = "Ayuda",
		.Help_Title           = "Ayuda",
		.Help_Text            = "Preajustes: elige uno de la lista para ver sus efectos y pulsa Activar (o Intro) para cargarlo en EasyEffects. Los más usados están a un clic (Alt+1 a Alt+5). Pulsa un efecto o la curva del ecualizador para abrir sus ajustes en el editor. Efectos activos (Ctrl+B) apaga o enciende todos los efectos a la vez. Tab pasa de un control a otro y Ctrl+Tab entre Salida y Entrada. Un efecto tachado está apagado en ese preajuste.\nEditar (Ctrl+E): cambia el nombre de un preajuste; añade, quita, ordena y enciende o apaga sus efectos; ajusta sus valores. Aplicar y escuchar (Ctrl+Intro) te deja oír un cambio antes de guardarlo, y Cancelar deja el preajuste como estaba. Insert añade un efecto, Ctrl+Z deshace, Ctrl+S guarda.\nAjustes: arrastra un deslizador, pulsa Izq./Der. (Mayús para pasos grandes) o haz clic en el valor para escribirlo. La marca bajo un deslizador es el valor por defecto de EasyEffects; clic derecho en un ajuste (o Retroceso) para volver a él, o Ctrl+R para todo el efecto. El ecualizador muestra sus bandas como barras: arrastra una hacia arriba o abajo, o usa Izq./Der. para elegir banda y Arriba/Abajo para cambiarla; las barras muestran ±12 dB, la fila de una banda llega a ±36. Cancelar o Esc deshace lo que cambiaste en el diálogo.\nCarga automática (Ctrl+L): elige el preajuste que EasyEffects carga cuando el sonido sale por un puerto de un dispositivo, como los auriculares.\nRecomendados: añade los preajustes de Presetray; los tuyos nunca se reemplazan.\nLos preajustes eliminados van a la papelera y se pueden recuperar desde tu gestor de archivos. Presetray solo edita los archivos de EasyEffects; el sonido lo sigue haciendo EasyEffects.",
		.Current_Tag          = "actual",
		.In_Preset_Tag        = "en este preajuste",
		.Picker_Keys_Hint     = "Arriba/Abajo o una letra: elegir · Intro: escoger · Esc: cancelar",
		.Defaults             = "Predeterminados",
		.Done                 = "Cerrar",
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
		.Autoload_Keys_Hint   = "Arriba/Abajo: moverse · Intro: elegir preajuste · Ctrl+Tab: Salida/Entrada · Esc: volver",
		.Tray_More            = "Más preajustes...",
		.Tray_Open            = "Abrir Presetray",
		.Tray_Quit            = "Salir",
		.Tray_Autostart       = "Iniciar con la sesión",
		.Autostart_Failed     = "No se pudo cambiar la entrada de inicio en ~/.config/autostart.",
		.No_Tray              = "No hay bandeja del sistema: cerrar la ventana cierra la app.",
		.Refreshed            = "Lista de preajustes actualizada.",
		.Language_Saved       = "Idioma guardado.",
		.Language_Save_Failed = "No se pudo guardar el idioma: %v",
		.About_Neutral        = "Sin color: solo protección contra la distorsión",
		.About_Bass_Boost     = "Graves fuertes y profundos",
		.About_Electronic_Bass= "Subgraves y brillo para música electrónica",
		.About_Gentle_V       = "Graves y agudos más llenos para rock y pop",
		.About_Warm           = "Cálido y suave, para jazz y música acústica",
		.About_Bright         = "Más claridad y detalle",
		.About_Low_Volume     = "Mantiene graves y agudos a volumen bajo",
		.About_Movie_Night    = "Diálogos claros, explosiones más suaves",
		.About_Spoken_Word    = "Podcasts y vídeos: voces claras y parejas",
		.About_Gaming         = "Pasos y detalles se oyen mejor",
		.About_Headphone_Crossfeed= "La música con auriculares suena menos dentro de la cabeza",
		.About_Laptop_Speakers= "Sonido más lleno en altavoces de portátil",
		.About_Clear_Call     = "Llamadas y reuniones",
		.About_Podcast_Voice  = "Grabar tu voz, eses más suaves",
		.About_Stream_Chat    = "Streaming y chat de voz en juegos",
		.About_Noisy_Room     = "Quita mucho ruido en cuartos ruidosos",
		.Recommended_Installed= "Se añadieron los preajustes recomendados de Presetray",
		.Recommended_Added    = "Se añadieron %d preajustes",
		.Recommended_Add_Error= "No se pudieron añadir los preajustes: %v",
		.Recommended_Flag_Error= "No se pudo guardar tu respuesta: %v",
		.Recommended_Button   = "Recomendados...",
		.Recommended_Title    = "Preajustes recomendados",
		.Recommended_Hint     = "Preajustes ajustados por Presetray. Añadir uno nunca reemplaza un preajuste que ya tengas.",
		.Recommended_Add      = "Añadir",
		.Recommended_Added_Tag= "Añadido",
		.Recommended_Add_All  = "Añadir todos",
		.Recommended_Keys_Hint= "Arriba/Abajo: elegir · Intro: añadir · Ctrl+Tab: Salida/Entrada · Esc: volver",
		.Ask_Recommended_Title= "¿Añadir los preajustes recomendados?",
		.Ask_Recommended_Body = "Presetray trae preajustes para música, películas, juegos y tu micrófono. Se añaden junto a los tuyos; ninguno de los tuyos cambia. También puedes añadirlos más tarde desde Recomendados.",
		.Not_Now              = "Ahora no",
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
	dir = strings.concatenate({config, "/presetray"}, context.temp_allocator)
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

// One line on what an effect does, for the "Add effect" list and its settings; "" for an unknown id.
effect_description :: proc(id: string) -> string {
	en, es: string
	switch id {
	case "autogain":              en, es = "Keeps loudness steady by adjusting the volume automatically.", "Mantiene el volumen constante ajustándolo automáticamente."
	case "autotune":              en, es = "Corrects the pitch of a voice to the nearest note.", "Corrige la afinación de una voz a la nota más cercana."
	case "bass_enhancer":         en, es = "Adds harmonics so the bass sounds fuller, even on small speakers.", "Añade armónicos para que los graves suenen más llenos, incluso en altavoces pequeños."
	case "bass_loudness":         en, es = "Boosts the bass at low volume, where the ear hears less of it.", "Refuerza los graves a volumen bajo, donde el oído los percibe menos."
	case "compressor":            en, es = "Narrows the gap between loud and quiet parts.", "Reduce la diferencia entre las partes fuertes y las suaves."
	case "convolver":             en, es = "Applies an impulse response: a room's reverb, or speaker and headphone correction.", "Aplica una respuesta de impulso: la reverberación de una sala o una corrección de altavoces o auriculares."
	case "crossfeed":             en, es = "Blends a little of each channel into the other, for less tiring headphone listening.", "Mezcla un poco de cada canal en el otro, para escuchar con auriculares sin cansarse."
	case "crosstalk_canceller":   en, es = "Cuts the sound of each speaker reaching the opposite ear, for a wider stereo image.", "Reduce el sonido de cada altavoz que llega al oído contrario, para un estéreo más amplio."
	case "crusher":               en, es = "Lowers bit depth and sample rate for a lo-fi, distorted sound.", "Reduce la resolución y la frecuencia de muestreo para un sonido lo-fi y distorsionado."
	case "crystalizer":           en, es = "Sharpens transients so compressed audio sounds crisper.", "Realza los transitorios para que el audio comprimido suene más nítido."
	case "deepfilternet":         en, es = "Removes background noise from a voice with a neural network.", "Elimina el ruido de fondo de una voz con una red neuronal."
	case "deesser":               en, es = "Softens harsh s and sh sounds in a voice.", "Suaviza las eses y otros sonidos sibilantes de una voz."
	case "delay":                 en, es = "Delays the left or right channel, to line up speakers.", "Retrasa el canal izquierdo o el derecho, para alinear altavoces."
	case "echo_canceller":        en, es = "Removes the speakers' sound that the microphone picks up.", "Elimina del micrófono el sonido que capta de los altavoces."
	case "equalizer":             en, es = "Raises or lowers frequency bands to shape the tone.", "Sube o baja bandas de frecuencia para dar forma al tono."
	case "exciter":               en, es = "Adds high harmonics for more presence and brightness.", "Añade armónicos agudos para dar más presencia y brillo."
	case "expander":              en, es = "Makes quiet parts quieter: the opposite of a compressor.", "Hace más suaves las partes suaves: lo contrario de un compresor."
	case "filter":                en, es = "Cuts frequencies above, below or around a point (low-pass, high-pass, band).", "Corta frecuencias por encima, por debajo o alrededor de un punto (paso bajo, paso alto, banda)."
	case "gate":                  en, es = "Mutes the sound while it stays below a threshold, such as noise between words.", "Silencia el sonido mientras está bajo un umbral, como el ruido entre palabras."
	case "harmonizer":            en, es = "Adds voices at other pitches to make harmonies.", "Añade voces en otros tonos para formar armonías."
	case "level_meter":           en, es = "Measures loudness (LUFS) without changing the sound.", "Mide la sonoridad (LUFS) sin cambiar el sonido."
	case "limiter":               en, es = "Keeps peaks under a ceiling so the sound never clips.", "Mantiene los picos bajo un techo para que el sonido nunca sature."
	case "loudness":              en, es = "Adapts the tone to the volume, so music keeps its balance when quiet.", "Adapta el tono al volumen, para que la música conserve su equilibrio a volumen bajo."
	case "maximizer":             en, es = "Raises the overall loudness while keeping peaks under control.", "Sube la sonoridad general manteniendo los picos bajo control."
	case "midside_equalizer":     en, es = "Equalizes the centre (mid) and the sides of the stereo image separately.", "Ecualiza por separado el centro (mid) y los lados de la imagen estéreo."
	case "multiband_compressor":  en, es = "A compressor that works on several frequency bands separately.", "Un compresor que trabaja por separado en varias bandas de frecuencia."
	case "multiband_gate":        en, es = "A gate that works on several frequency bands separately.", "Una puerta de ruido que trabaja por separado en varias bandas de frecuencia."
	case "pitch":                 en, es = "Shifts the pitch up or down without changing the speed.", "Sube o baja el tono sin cambiar la velocidad."
	case "reverb":                en, es = "Adds the reflections of a room or hall.", "Añade las reflexiones de una sala o un auditorio."
	case "rnnoise":               en, es = "Removes background noise from a voice with a small neural network.", "Elimina el ruido de fondo de una voz con una red neuronal pequeña."
	case "speex":                 en, es = "Noise suppression, echo removal and gain control for a voice (Speex).", "Supresión de ruido, eliminación de eco y control de ganancia para una voz (Speex)."
	case "stereo_tools":          en, es = "Adjusts stereo width, balance, panning and channel phase.", "Ajusta la anchura estéreo, el balance, el panorama y la fase de los canales."
	case "voice_suppressor":      en, es = "Lowers the voice in the centre of a song, karaoke-style.", "Baja la voz del centro de una canción, como en un karaoke."
	}
	return lang == .Spanish ? es : en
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
