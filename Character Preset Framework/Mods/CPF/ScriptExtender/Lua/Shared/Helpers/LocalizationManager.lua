-- Centralized localization management for the mod

LocalizationManager = {}

-- ============================================================================
-- LOCALIZATION KEYS
-- All loca string UUIDs should be defined here as constants
-- Format: DESCRIPTIVE_NAME = "uuid-from-loca-xml"
-- ============================================================================
LocalizationManager.Keys = {
    UI_BUTTON_OK = "hab1a5f03d22a48abbf63ebd7273b8edd5f1a",
    UI_BUTTON_CANCEL = "hfb0f1f1f85da401585ef720ab6d1ef0ef31d",
    UI_BUTTON_YES = "hee06e0059ca44ccf9b6bb69bf6968d2a3d23",
    UI_BUTTON_NO = "hd31aa4de029b4685b44e81dcaf8f2b0c1c48",

    -- MessageBox Defaults
    MSG_TITLE_CONFIRMATION = "he3112f7c5b0f438bae3e1109d81408192c53",

    -- State.lua Status Messages
    STATUS_FOUND_PRESETS_SINGULAR = "h18474c6f79604d669add8acc02bac4e072ec",
    STATUS_FOUND_PRESETS_PLURAL = "h398fbf77a6d34acd99c810699f4871ab00ad",
    STATUS_ERROR_REGISTRY_NOT_AVAILABLE = "h4351c6200bc6444694c54fbfb0854297a465",
    STATUS_SELECTED_PRESET = "h17d66385df014e799229d1f512a1eca84dc5",
    STATUS_ERROR_PLAYER_NOT_FOUND = "ha7361001a4d64d779db31dfe08cb911a9dae",
    STATUS_ERROR_CAPTURE_FAILED = "h19b6fafe898e435891600946a60cb850a119",
    STATUS_CAPTURED_DATA = "ha83198c86e44496b941eff8ea174111ceffa",
    STATUS_ERROR_NO_DATA_TO_SAVE = "h46324266d5dd4d69bbc02dd2ba9f525166f4",
    STATUS_ERROR_NAME_REQUIRED = "he4bb5b307b574fe789ade55535619f5cf6g6",
    STATUS_ERROR_PRESET_MODULE_NOT_LOADED = "ha36c2bcf0b6f4fcc81a6592a4d62538d1g0b",
    STATUS_ERROR_CREATING_PRESET = "ha75f41d9fa6649bb826edf8b93c56901c4g9",
    STATUS_ERROR_DISCOVERY_NOT_AVAILABLE = "h8b13d31cbbc14264b15a62eb9a353c737d18",
    STATUS_PRESET_SAVED = "hafc884e8f1904e40aeae71edc0702235dbf9",
    STATUS_PRESET_ARCHIVED = "ha816591c0bde42b9871dc371a9a9ed1a29d8",
    STATUS_PRESET_UNARCHIVED = "h9c7e5f3a1d8b6c4e2a0f9d8c7b6a5e4d3c2b",
    STATUS_PRESET_DELETED = "h41e8b95fa35d4157a9570e9d14ad32e4692g",
    STATUS_ERROR_APPLY_NOT_AVAILABLE = "h978a79713fe247c783e857f994ec6c5195cb",
    STATUS_ERROR_PLAYER_UUID_NOT_FOUND = "h3b8299aae0f1475c984bfa77abf9ee0c38f3",
    STATUS_APPLIED_PRESET = "he0a8f474eb6d4167801d0123ab1bda09262c",
    STATUS_APPLIED_PRESET_WITH_WARNINGS = "h8fb25a8e511a4365b884ebfbc8a1dcf8bba2",
    STATUS_FAILED_APPLY_PRESET = "h800b262a6dc14c9ca4ec98a796a09636dg44",
    STATUS_FAILED_APPLY_PRESET_WITH_WARNINGS = "hcd0f6c359c4f4c68885528dd3688003d184a",
    STATUS_ERROR_IMPORT_EMPTY = "h08f455b31e964a2c83e804ed9aae1aa0eee5",
    STATUS_IMPORT_ERROR = "h7b9091979433406ea3859d7d9d9569eadb1b",
    STATUS_IMPORTED_PRESET = "hb863571eb8cb4db68615e3a82e673f774171",
    STATUS_ERROR_REGISTER_PRESET = "h0a78cf3d6c604445b6be5a19a4795506gc07",
    STATUS_ERROR_ARCHIVE_PRESET = "h06c4579a68f84fe5a28a4504aad8cc1d1cb1",
    STATUS_ERROR_UNARCHIVE_PRESET = "h61a584dbd1f54912a024eff437f503fc8300",
    STATUS_ERROR_DELETE_PRESET = "h366ad1b19f5340cbaff51497205865fa3f64",

    -- HandleApplyPreset.lua Warnings
    WARN_MISSING_DATA = "h2db4b2e15b2443409523abd9d1e0a07f9aeg",
    WARN_INVALID_PRESET = "h1efead2668c34518b8903140aed8815fbabd",
    WARN_ENTITY_NOT_FOUND = "h94c17ed18d90428aa5bb08df1c91f0304960",

    -- Window.lua
    UI_BUTTON_REFRESH = "h6c51e75d61fc4a4d8ddffd2ca0001860de2b",
    UI_BUTTON_IMPORT = "h80bfb11d4256473097146840ace2cb63g662",
    UI_BUTTON_PRESET_CREATION = "h683bb9e5226843279de8502d325b3cf018g5",
    UI_HEADER_PRESET_LIST = "hc27829ee46184f29ac0eade3a68796ddf8gf",
    UI_TEXT_NO_COMPATIBLE_PRESETS = "hdbcd62a9150f4a8c9a8fbcc3251d13ca9dec",
    UI_TEXT_INCOMPATIBLE_PRESETS = "h009264f133fb4ad283d5df5b0de5d7217ced",
    UI_TEXT_INCOMPATIBLE_PRESETS_TOOLTIP = "h606727e2b83f42999b7a716f8f29979582de",
    UI_TEXT_ARCHIVED_PRESETS = "h3f8a9d2e7c4b4a1f9e6d5c8b7a6f5e4d3c2b",
    UI_ERROR_UNKNOWN_MODE = "h32d901cc74ff475297bbc46ff1c06fe3c6eg",

    -- MCMIntegration.lua
    MCM_TAB_PRESET_MANAGER = "h89d42e98322d4268b2b76dcc0b18ceaae5c6",
    MCM_MSG_UNARCHIVED_SUCCESS = "hc2a1f9d162cf4764941e7e7b09ecbc182301",
    MCM_MSG_UNARCHIVED_FAILURE = "h5bfe58e13875413facf003e39ad3000f5g52",
    MCM_MSG_RESET_SUCCESS = "hf96c5f584ef64d67afd0ea721cc29d74991a",
    MCM_MSG_RESET_FAILURE = "h8ef2d1955abb4433a0dcb4050a0b4bdefab5",

    -- CreateMode.lua
    UI_CREATE_HEADER = "hb9ac2e174c1e48fbb605a7c86f48a42754fd",
    UI_LABEL_COPY_FROM = "h8475755fafd546cb81b5079210029f09ae76",
    UI_COMPATIBLE_WITH = "h3ce17a93b63d4a7699b28338fe20e0a24f7b",
    VANILLA_DREAM_GUARDIAN = "h23555fffg0d25g4741gbea4g02886869ab05",
    UI_SOURCE_DREAM_GUARDIAN = "h2032d7ec1473443f81c0d7ff9a012fba7ff2",
    UI_LABEL_NAME = "hc8ef5df3679f4d6fb2b2d64705d5c03f7890",
    UI_LABEL_AUTHOR = "h5d602891c7a54987b1e45504826e276d10e5",
    UI_LABEL_VERSION = "h8cefdfe321f54bcb8e162485c7925cf05985",
    UI_BUTTON_SAVE = "h1c71aabdfd00464c9d96c676a2c0e6cc3egd",
    UI_HEADER_CAPTURED_ATTRIBUTES = "hf88f70878c104b3d993b3a48891c08503ba3",
    UI_MSG_NO_DATA_CAPTURED = "he001c04c8a80412982d5dd4822f02fbb7023",

    -- ImportMode.lua
    UI_ERROR_SE_VERSION = "hb7f9bfae60e44eb082deb2f9beb542aebfec",
    UI_IMPORT_PAGE = "h0a096d5fc9834b5d9217f17476c6f4d1e05b",
    UI_MSG_PASTE_JSON = "hee5043fa5f3d4141acd588509fddf70a2035",
    UI_BUTTON_IMPORT_NAMED = "h67d6534f54124fab86a060570e02a61b1ag1",

    -- ViewMode.lua
    UI_MSG_NO_PRESETS = "he81f58cb726d4abf953da5d69464c75aa38c",
    UI_MSG_SELECT_PRESET = "h30dd1b4e74ca45e8824e30489d6e9aa6ec63",
    UI_MSG_ALL_PRESETS_ARCHIVED = "h2dbaf25970eb41acb8dfc3b5a51f998ab91b",
    UI_MSG_ALL_PRESETS_INCOMPATIBLE = "h76188ed9f93042119da62fb0c1da1a0668cc",
    UI_MSG_ALL_ARCHIVED_AND_INCOMPATIBLE = "h50a1d67bb16b4f60ae1b93c8055500c520e6",
    UI_LABEL_NAME_VALUE = "h9050a5972dc84d19b0cbb451b5bb4b03520b",
    UI_LABEL_AUTHOR_VALUE = "h66efb8618f534cdc9c230ddae89220a0d516",
    UI_LABEL_VERSION_VALUE = "haadf3be5009346978ee68b60e4b249b16007",
    UI_LABEL_ID_VALUE = "h44f6be68e24249c5aa81f058f6737b41f0e3",
    UI_LABEL_SOURCE_VALUE = "h6a35cc10ba9c495f92d544d2da6f6a54d1bg",
    UI_HEADER_MODS_USED = "hbf8533fc643f4377a89c2baeb9741df9dd3d",
    UI_HEADER_COMPATIBILITY_WARNINGS = "h958763badc08489cb1eb779c2ec82019c1e0",
    UI_BUTTON_APPLY = "h4fefda7199694bc78271c533da7cb00aa653",
    UI_MISSING_MOD = "h260064d4905642cbaf2f04ca04e7bef407bb",
    UI_WARN_MISSING_MOD = "h836f1668294f4e6f8967ed01a320f7767g40",
    UI_MSG_COMPATIBILITY_WARNING = "hf6f1da3cd40b4119acffc9c6513bd22f7514",
    UI_TITLE_COMPATIBILITY_WARNING = "h2d9f1ea6dff841a984ed22f83974fa24bee3",
    UI_BUTTON_ARCHIVE_PRESET = "h56e4c13b0e464c6094a2fb7d312f814bgc11",
    UI_BUTTON_UNARCHIVE_PRESET = "h7e2f9a4c8d5b6c3e1a9f8d7c6b5a4e3d2c1b",
    UI_BUTTON_DELETE_PRESET = "hfd19df03e87b4ff7a1a15c54f491744d266c",
    UI_TITLE_DELETE_PRESET = "h05bf6fc3129b449ca8c3fe0e372506c8393g",
    UI_MSG_DELETE_PRESET_CONFIRM = "h46c2ba9b55a74667ac55a97cee0d6f373921",
    UI_EDIT_PRESET = "h16cb6fcag8e6dg4b32ga85fg845880e4c20f",
    UI_EDIT_REPLACE_APPEARANCE = "h5b807a1fg2d6eg404eg81dcg70e558ea34c2",
    UI_MSG_EDIT_PRESET_CONFIRM = "h55f4827ega50cg4e20gb4fbgc0c7b492f1bf",
    UI_MSG_OVERWRITE_PRESET_CONFIRM = "he472ecc3g84ebg4926g8bedgb69a57eaf104",
    STATUS_EDIT_FIELDS_REQUIRED = "hedfaf8adg81ffg4c37g9500g14944dc9d57a",
    STATUS_ERROR_EDIT_PRESET = "h02ec401fgc335g4466g904egab20d51be351",
    STATUS_EDIT_CHECK_FILE = "ha8c99b8cg33f6g4c49gafe4gaeeca287148f",
    UI_HEADER_VISUALS = "hef5c19de8f3c4301aa68ac124e119b279c13",
    UI_MSG_NO_DATA_AVAILABLE = "h88848f5c497a493195cd9450325909db6cc1",

    -- DependencyScanner.lua Resource Types
    RESOURCE_SKIN_COLOR = "hc81ba7bcgb2ccg4423ga050g253fd53ce2c9",
    RESOURCE_EYE_COLOUR = "h1203122ag1146g4759ga531g57ccd5ef36da",
    RESOURCE_HAIR_COLOUR = "h6ed36c54g1a3dg4c46g9987gd5882613ae05",
    RESOURCE_MATERIAL = "h959b01c5g0a34g4d08gbf99g854ac742a452",
    RESOURCE_MATERIAL_OVERRIDE = "h18016894a1b44ba9b36f6d4a7aa64e11ee1d",
    RESOURCE_PASSIVE_FEATURE = "h186cae7a51a14c85aebbb6c6dd11671af8ef",
    RESOURCE_PRESET = "h6bf62ca9ded54abb86e73cb6643bb381fb1c",
    RESOURCE_VOICE_LINE = "h81102ec7gef4dg42edg85b5g60d7fb1d13f9",
    RESOURCE_COLOUR_DEFINITION = "hf97df5b78bab40b39c7764d5dc8a84e77a5e",
    RESOURCE_EQUIPMENT_ICON = "hefc36cdda0a84b8590d2ad967c206cac657b",
    RESOURCE_ICON_SETTINGS = "hd95b57162db648b099f1113aa2dce3cf2d7a",

    -- Preset compatibility and validation warnings
    COMPAT_WARN_BODY_SHAPE = "hb068d9f9741b4a4ba72211c599bccf5671b8",
    COMPAT_WARN_BODY_TYPE = "h5939b98d351d421bbc40fa1c2663778c6a80",
    COMPAT_WARN_RACE = "h5ef070cb861841f8b1e3fb40bf9b0d40c915",
    COMPAT_WARN_SUBRACE = "h644622bd0418440b9a5d5efb4a5f68221bfe",
    UI_MSG_APPLY_WITH_WARNINGS = "hb6872618gd903g4729gbf61g7d5fa98a6bb0",

    WARN_MISSING_VISUALS = "hbc5703a4ga39fg5eb2gba88gf38d6379fda5",
    WARN_MISSING_MATERIALS = "h25168a2bg661bg5b96ga93ag9cf682e02525",
    WARN_NO_CURRENT_MATERIAL = "h44008cf0g659cg5270ga1e4gc4ab04a5ce22",
    UI_KEEP_MATERIALS = "h5509ee41g04cfg5ee3g82abga811ab99cda9",
    UI_KEEP_MATERIALS_HELP = "h86e1a7dag3e4fg5abag9210g6e2cb006860e",
    UI_KEPT_MATERIALS = "h1c3c238bgfaa8g5481g8d4eg7f41bb9bf6d9",

    STATUS_CC_UNDONE = "h9fd155bbg3969g47bdg81eag95446b3977c1",
    STATUS_CC_NOTHING_TO_UNDO = "h1158943bgb760g43a1g92bdga94e6a9bcf4c",
    UI_BUTTON_UNDO_APPLY = "h6b95dd35gef9eg43d4g98dfgabb5c49c5251",
    CC_WARN_BODY_CHANGE = "h200d2cf8g239ag45a3g89d4gebeaef14dbab",
    CC_WARN_NOT_APPLIED = "h1c5334cag728eg4632g855dg901b905ad38b",
    CC_PROMPT_TITLE = "h39e5c390g5253g4097gb7d3g1f801f7da4ea",
    CC_PROMPT_UNDO = "hb2febb44g7bc8g42b8gb2a1g9fb688901b17",
    CC_PROMPT_DO_NOT_ASK = "h2a8fa699g12fcg452egb0c8gcbc840a9afaf",
    CC_ERROR_CLOSED = "h3ade1a83g182bg4ecfg8b27gb627c3300362",
    CC_ERROR_GUARDIAN_PAGE = "h168c4247gcc38g4098g8ba9gebbde68a522c",
    CC_ERROR_RACE = "hb98127b9gac47g4645g8fc6g649d2d59c7a7",
    CC_ERROR_BODY = "h8e91fe9cg81a7g42a3g9656gd2487f8cbea0",
    WARN_MISSING_COLORS = "haaf7d574g68ddg46afga0c9g4b7dd4d64e74",
    CC_LABEL_SLIDERS = "h6e666cc2g805bg47efgac62g07b999d97f05",
    CC_ERROR_BUSY = "h7e88a3b1g492ag49ffg8f75g73508cc3699a",
    CC_ERROR_LOCKED = "hb1abab8agee9eg408bg9b97g37236298ce64",

    -- Vanilla game localization handles
    VANILLA_FEMALE = "h4d28f1b3g3fb8g48d6ga015g7f6ef4a6ba7f",
    VANILLA_MALE = "h76bd1643g7510g40a2g923bgd4150ceadbb2",
    VANILLA_STRONG = "h9703189eg7d5dg4376gb2f5gbd362b8728db",

    -- ValueSerializer.lua
    VALUE_NONE = "h30640f00f0584cf8a5062646bb57d5807cgd",
    VALUE_MEDIUM = "h12fc8ad09fc44da381f05bf59ae1f1f4fffb",
}

-- ============================================================================
-- CORE FUNCTIONS
-- ============================================================================

--- Runs important string operations on localized strings
--- @param locaStr string The localized string
--- @return string - The new string
function LocalizationManager.ProcessLocalizedString(locaStr)
    local replacedBr = VCString:ReplaceBrWithNewlines(locaStr)
    return replacedBr
end

--- Get a simple (non-interpolated) localized string
--- @param key string The UUID key from LocalizationManager.Keys
--- @return string The localized string
function LocalizationManager.Get(key)
    local result = Ext.Loca.GetTranslatedString(key)

    -- Error handling: detect missing translations
    if not result or result == "" or result == key then
        Ext.Utils.PrintWarning("[LocalizationManager] Missing translation for key: " .. key)
        return "[NO LOCA: " .. key .. "]"
    end

    local processedLocaStr = LocalizationManager.ProcessLocalizedString(result)

    return processedLocaStr
end

--- Get a localized string with positional interpolation
--- Replaces [1], [2], [3], etc. with provided arguments
--- @param key string The UUID key from LocalizationManager.Keys
--- @param ... any Values to interpolate into [1], [2], [3], etc.
--- @return string The localized and interpolated string
function LocalizationManager.Format(key, ...)
    local template = Ext.Loca.GetTranslatedString(key)
    local args = { ... }

    -- Error handling: detect missing translations
    if not template or template == "" or template == key then
        Ext.Utils.PrintWarning("[LocalizationManager] Missing translation for key: " .. key)
        return "[NO LOCA " .. key .. "]"
    end

    -- Check if we have enough arguments for placeholders
    -- if LocalizationManager.DEBUG_MODE then
    --     local maxPlaceholder = 0
    --     template:gsub("%[(%d+)%]", function(n)
    --         maxPlaceholder = math.max(maxPlaceholder, tonumber(n))
    --     end)

    --     if #args < maxPlaceholder then
    --         Ext.Utils.PrintWarning(string.format(
    --             "[LocalizationManager] Argument mismatch for key %s: template expects %d args, got %d",
    --             tostring(key), maxPlaceholder, #args
    --         ))
    --     end
    -- end

    -- Replace [1], [2], [3], etc. with provided arguments
    local result = template:gsub("%[(%d+)%]", function(n)
        local index = tonumber(n)
        local value = args[index]

        -- Return the value or keep the placeholder if missing
        if value ~= nil then return tostring(value) end
        return "[" .. n .. "]"
    end)

    if not result then CPFWarn(0, "Couldn't format localized string" .. key) end

    local processedLocaStr = LocalizationManager.ProcessLocalizedString(result)

    return processedLocaStr
end

--- Get a localized string with plural support
--- Automatically selects singular or plural form based on count
--- @param singularKey string The UUID key for singular form
--- @param pluralKey string The UUID key for plural form
--- @param count number The count to determine singular/plural
--- @param ... any Additional values to interpolate
--- @return string The localized and interpolated string
function LocalizationManager.FormatPlural(singularKey, pluralKey, count, ...)
    local key = pluralKey
    if count == 1 then key = singularKey end
    return LocalizationManager.Format(key, count, ...)
end

Loca = LocalizationManager

return LocalizationManager
