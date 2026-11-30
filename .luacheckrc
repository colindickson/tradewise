-- luacheck config for the Tradewise addon. Run: luacheck Tradewise CraftOrSell
std = "lua51"
max_line_length = false
codes = true

exclude_files = { "tests/", "price-share/", ".release/" }

ignore = {
  "212", -- unused argument: WoW callbacks get (self, event, ...) whether we use them or not
  "411", -- variable redefined in the same scope
  "421", -- shadowing a local
  "431", -- shadowing an upvalue
}

-- Globals the addon defines (saved variables, slash command, addon compartment hooks).
globals = {
  "TradewiseDB",
  "CraftOrSellDB",
  "SLASH_TRADEWISE1",
  "SlashCmdList",
  "Tradewise_OnAddonCompartmentClick",
  "Tradewise_OnAddonCompartmentEnter",
  "Tradewise_OnAddonCompartmentLeave",
}

-- WoW API, frames and other addons the code reads. Add new API names here when you use them;
-- a name missing from this list is usually a typo.
read_globals = {
  -- Lua extensions in WoW
  "date", "time", "strtrim", "tinsert", "wipe", "hooksecurefunc",

  -- Namespaces
  "C_AddOns", "C_AuctionHouse", "C_Container", "C_Item", "C_MerchantFrame", "C_Spell",
  "C_Timer", "C_TradeSkillUI", "Enum", "EventRegistry", "Settings", "TooltipDataProcessor",

  -- Functions
  "CalculateAuctionDeposit", "ContainerFrame_Update", "CreateColor", "CreateFrame",
  "CreateSettingsListSectionHeaderInitializer", "GetAddOnMetadata", "GetAuctionDeposit",
  "GetAuctionItemInfo", "GetAuctionSellItemInfo", "GetBuildInfo", "GetContainerNumSlots",
  "GetCursorPosition", "GetInboxHeaderInfo", "GetInboxInvoiceInfo", "GetInboxItem",
  "GetInboxNumItems", "GetItemCount", "GetItemIcon", "GetItemInfoInstant", "GetMerchantItemID",
  "GetMerchantItemInfo", "GetMerchantNumItems", "GetMinimapShape", "IsAddOnLoaded", "GetNumAuctionItems", "GetNumSkillLines",
  "GetProfessionInfo", "GetProfessions", "GetRealZoneText", "GetRealmName", "GetSkillLineInfo",
  "GetSpellInfo", "GetTime", "GetTradeSkillLine", "InterfaceOptionsFrame_OpenToCategory",
  "InterfaceOptions_AddCategory", "IsControlKeyDown", "IsShiftKeyDown", "PostAuction",
  "UIFrameFadeOut", "UnitName",

  -- Frames, mixins and tables
  "AuctionFrame", "AuctionHouseFrame", "BankFrame", "ContainerFrameCombinedBags", "GameTooltip",
  "ItemRefTooltip", "Minimap", "MinimalSliderWithSteppersMixin", "ProfessionsFrame",
  "ProfessionsRecipeListRecipeMixin", "UIParent", "UISpecialFrames", "ITEM_QUALITY_COLORS",

  -- Constants and global strings
  "AUCTION_EXPIRED_MAIL_SUBJECT", "AUCTION_REMOVED_MAIL_SUBJECT", "AUCTION_SOLD_MAIL_SUBJECT",
  "BANK_CONTAINER", "LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "NUM_BAG_SLOTS",
  "NUM_BANKBAGSLOTS", "NUM_CONTAINER_FRAMES", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",

  -- Other addons
  "Auctionator", "Baganator", "ElvUI", "LibStub",
}
