-- Generated from source/ by build_mod.py; edit source instead.
function Client_GameRefresh(game)
 if CampaignPendingLayer and CampaignPendingLayer.IsVisible() then CampaignPendingLayer.Rebuild() end
 if CampaignEliteLayer and CampaignEliteLayer.IsVisible() then CampaignEliteLayer.Rebuild() end
end
