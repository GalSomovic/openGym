Screen translations that are finished but not shipped yet, kept out of the String Catalogs so the
app only offers languages whose screens, exercise names and instructions are all translated
(apple/core/gen-i18n.mjs SHIP_LANGS lists the engine side). Each file maps a catalog path to
{key: localization}; to ship a language, put its entries back under "localizations" in those
catalogs and add it to SHIP_LANGS.
