#include "psi_inc_psifunc"
#include "psi_inc_pwresist"
#include "psi_spellhook"
#include "prc_inc_spells"
#include "psi_inc_enrgypow"

const string ENCURR_ACTIVE                = "PRC_Power_EnergyCurrent_Active";
const string ENCURR_MAIN_TARGET           = "PRC_Power_EnergyCurrent_MainTarget";
const string ENCURR_RETARGET_PENDING      = "PRC_Power_EnergyCurrent_RetargetPending";
const string ENCURR_NEW_TARGET            = "PRC_Power_EnergyCurrent_NewTarget";
const string ENCURR_RETARGET_USED_ROUND   = "PRC_Power_EnergyCurrent_RetargetUsedThisRound";
const string SECONDARY_TARGETS_ARRAY      = "PRC_Power_EnergyCurrent_SecondaryTargets";

		void main()
		{
			object oManifester = OBJECT_SELF;
			object oTarget     = PRCGetSpellTargetObject();

			SendMessageToPC(oManifester, "psi_mv_encurr fired.");

			if(!GetLocalInt(oManifester, ENCURR_ACTIVE))
			{
				SendMessageToPC(oManifester, "Energy Current is not active.");
				return;
			}

			if(!GetIsObjectValid(oTarget))
			{
				SendMessageToPC(oManifester, "Invalid target.");
				return;
			}

			if(oTarget == oManifester)
			{
				SendMessageToPC(oManifester, "You cannot move Energy Current onto yourself.");
				return;
			}

			SetLocalObject(oManifester, ENCURR_MAIN_TARGET, oTarget);
			array_delete(oManifester, SECONDARY_TARGETS_ARRAY);

			DeleteLocalInt(oManifester, ENCURR_RETARGET_PENDING);
			DeleteLocalObject(oManifester, ENCURR_NEW_TARGET);

			SendMessageToPC(oManifester, "Energy Current switched targets immediately.");
		}