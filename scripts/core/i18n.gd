class_name I18n
extends RefCounted
## Localization helpers. Translations live in assets/i18n/strings.csv (keys are the
## English source text, so anything untranslated falls back to English) and are
## loaded through TranslationServer (project setting internationalization/locale/translations).
##
## In instance methods use tr("..."); in static functions use I18n.t("...").
## Strings inside const data are translated at display time; tools/i18n.py finds them
## through "# i18n-keys:", "# i18n-const:" and "# i18n:" comment markers.

## [locale, native name]. "" = follow the system language.
const LANGS := [
	["", "System default"],
	["en", "English"],
	["nl", "Nederlands"],
	["de", "Deutsch"],
	["fr", "Français"],
	["es", "Español"],
]
const SUPPORTED := ["en", "nl", "de", "fr", "es"]

## Dev override (--lang=de): applied at boot, never saved.
static var forced := ""


## Translate a message (static-safe tr()).
static func t(s: String) -> String:
	if s == "":
		return ""
	return String(TranslationServer.translate(s))


## Plural pick: singular when n == 1 (French also uses the singular for 0), else plural.
## Both forms are keys of their own in strings.csv.
static func tn(singular: String, plural: String, n: int) -> String:
	var one := n == 1 or (n == 0 and lang() == "fr")
	return t(singular if one else plural)


## The two-letter language currently in use.
static func lang() -> String:
	return TranslationServer.get_locale().substr(0, 2)


## Resolve a language setting ("" = system) to a supported locale.
static func resolve(setting: String) -> String:
	if forced != "":
		setting = forced
	if setting == "":
		setting = OS.get_locale_language()
	return setting if SUPPORTED.has(setting) else "en"


static func apply(setting: String) -> void:
	var loc := resolve(setting)
	if TranslationServer.get_locale() != loc:
		TranslationServer.set_locale(loc)


## Swap the GRAB / USE tokens of a hint for key names (whole words only, so words like
## PAUSE or GRABEN in translated text are left alone).
static func keyed(text: String, grab: String, use: String) -> String:
	var re := RegEx.create_from_string("\\bGRAB\\b")
	text = re.sub(text, grab.replace("$", "$$"), true)
	re = RegEx.create_from_string("\\bUSE\\b")
	return re.sub(text, use.replace("$", "$$"), true)
