#include "prc_inc_spells"

const string ENCURR_ACTIVE              = "PRC_Power_EnergyCurrent_Active";
const string ENCURR_MAIN_TARGET         = "PRC_Power_EnergyCurrent_MainTarget";
const string ENCURR_RETARGET_PENDING    = "PRC_Power_EnergyCurrent_RetargetPending";
const string ENCURR_NEW_TARGET          = "PRC_Power_EnergyCurrent_NewTarget";
const string ENCURR_RETARGET_USED_ROUND = "PRC_Power_EnergyCurrent_RetargetUsedThisRound";



void main()
{
    object oManifester = OBJECT_SELF;
    object oTarget = PRCGetSpellTargetObject();

    SendMessageToPC(oManifester, "psi_feat_move_encurr fired.");

    if(GetIsObjectValid(oTarget))
        SendMessageToPC(oManifester, "Valid target selected.");
    else
        SendMessageToPC(oManifester, "No valid target selected.");
}