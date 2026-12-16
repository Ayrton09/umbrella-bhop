/*
 * Umbrella Bhop
 *
 * Tools for bunny hop maps on Counter-Strike: Source: no fall damage,
 * no landing or damage slowdown, low gravity, scouts, checkpoints and
 * menus. Drop-in replacement for the old "Bhop" 1.2b plugin: same
 * commands, cvars and config file.
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

#include <sourcemod>
#include <sdktools>
#include <sdkhooks>

#pragma semicolon 1
#pragma newdecls required

#define PLUGIN_VERSION "1.0.0"

#define TEAM_T  2
#define TEAM_CT 3

#define MAX_PREFIXES      32
#define MAX_PREFIX_LENGTH 64

/* Green prefix, then back to the default chat color. */
#define CHAT_PREFIX "\x04[Bhop]:\x01 "

#define SLOT_PRIMARY 0

/* Collision groups: noblock uses the same one as Bhop 1.2b and the usual
 * noblock plugins, and players go back to the normal player group. */
#define COLLISION_NOBLOCK 2 /* COLLISION_GROUP_DEBRIS_TRIGGER */
#define COLLISION_PLAYER  5 /* COLLISION_GROUP_PLAYER */
#define NEVER_USED -100000.0 /* far enough back that no cooldown applies */

/* Commands with a cooldown. !s and !t have none. */
enum
{
	CD_SCOUT = 0,
	CD_LOWGRAV,
	CD_NORMAL,
	CD_BHOP,
	CD_HELP,
	CD_HELPITEM, /* explanations picked in the help menu, all together */
	CD_COUNT
};
#define DUCK_VIEW_HEIGHT 47.0 /* CS:S eye height when crouched */
#define SCOUT_RESERVE_AMMO 90 /* ammo_762mm_max on a stock CS:S server */

public Plugin myinfo =
{
	name        = "Umbrella Bhop",
	author      = "Ayrton09",
	description = "No fall damage, no slowdown, low gravity, scouts and checkpoints for bhop maps",
	version     = PLUGIN_VERSION,
	url         = "https://github.com/Ayrton09/umbrella-bhop"
};

ConVar g_cvEnabled;
ConVar g_cvMapPrefixes;
ConVar g_cvNoFallDamage;
ConVar g_cvLandSlowdown;
ConVar g_cvDamageSlowdown;
ConVar g_cvGravity;
ConVar g_cvGravityValue;
ConVar g_cvMaxScout;
ConVar g_cvCooldown;
ConVar g_cvNoBlock;
ConVar g_cvVersion;
ConVar g_cvScoutAmmoMax; /* ammo_762mm_max, from the game */

/* Active = sm_bhop_enabled and the current map matches the prefixes. */
bool g_bActive;
bool g_bLateLoad;
char g_sMap[PLATFORM_MAX_PATH];
char g_sPrefixes[MAX_PREFIXES][MAX_PREFIX_LENGTH];
int  g_iPrefixCount;

bool g_bNoBlocked[MAXPLAYERS + 1];  /* this plugin put the player in noblock */
bool g_bLowGrav[MAXPLAYERS + 1];      /* chose low gravity; also who gets normal gravity back */
bool g_bReminded[MAXPLAYERS + 1];     /* already got the !bhop reminder on this map */
bool g_bSpawnPending[MAXPLAYERS + 1]; /* spawn check already requested for the next frame */
int  g_iScoutsUsed[MAXPLAYERS + 1];   /* scouts received since the last spawn */

bool  g_bHasCheckpoint[MAXPLAYERS + 1];
bool  g_bCheckpointDucked[MAXPLAYERS + 1];
float g_vCheckpoint[MAXPLAYERS + 1][3];

float g_fLastUse[MAXPLAYERS + 1][CD_COUNT]; /* engine time of the last use that got past the cooldown */
bool  g_bWarned[MAXPLAYERS + 1][CD_COUNT];  /* already told to wait during this cooldown */

/* Checkpoints of players who disconnected, by SteamID, until the map changes:
 * {x, y, z, crouched}. */
StringMap g_smSaved;

public APLRes AskPluginLoad2(Handle myself, bool late, char[] error, int err_max)
{
	if (GetEngineVersion() != Engine_CSS)
	{
		strcopy(error, err_max, "Umbrella Bhop only runs on Counter-Strike: Source.");
		return APLRes_Failure;
	}
	g_bLateLoad = late;
	return APLRes_Success;
}

public void OnPluginStart()
{
	LoadTranslations("umbrella_bhop.phrases");

	g_cvEnabled = CreateConVar("sm_bhop_enabled", "1",
		"Turn the whole plugin on (1) or off (0). When off, or on a map that doesn't match sm_bhop_map_prefixes, it does nothing at all and its commands stay silent.",
		_, true, 0.0, true, 1.0);
	g_cvMapPrefixes = CreateConVar("sm_bhop_map_prefixes", "bhop_",
		"Comma-separated map name prefixes where the plugin works, e.g. \"bhop_, kz_\". Not case-sensitive. Empty = every map.");
	g_cvNoFallDamage = CreateConVar("sm_bhop_nofalldamage", "1",
		"Remove the damage taken when landing from a fall (1) or keep it (0). Map triggers still hurt.",
		_, true, 0.0, true, 1.0);
	g_cvLandSlowdown = CreateConVar("sm_bhop_landslowdown", "0",
		"Remove the slowdown caused by landing (1) or keep it (0).",
		_, true, 0.0, true, 1.0);
	g_cvDamageSlowdown = CreateConVar("sm_bhop_damageslowdown", "0",
		"Remove the slowdown caused by taking damage (1) or keep it (0).",
		_, true, 0.0, true, 1.0);
	g_cvGravity = CreateConVar("sm_bhop_gravity", "1",
		"Allow the !lowgrav and !normal commands (1) or not (0).",
		_, true, 0.0, true, 1.0);
	g_cvGravityValue = CreateConVar("sm_bhop_gravity_value", "0.6",
		"Gravity multiplier given by !lowgrav: 1 is normal gravity, 0.5 is half.",
		_, true, 0.1, true, 1.0);
	g_cvMaxScout = CreateConVar("sm_bhop_max_scout", "2",
		"How many scouts a player can get with !scout per life (the count resets on every spawn). 0 disables !scout.",
		_, true, 0.0, true, 100.0);
	g_cvCooldown = CreateConVar("sm_bhop_cooldown", "2",
		"Seconds a player has to wait before using !scout, !lowgrav, !normal, !bhop, !bhophelp or a help menu explanation again (each on its own). !s and !t have no cooldown. 0 = no cooldown.",
		_, true, 0.0, true, 10.0);
	g_cvNoBlock = CreateConVar("sm_bhop_noblock", "1",
		"Let alive players walk through each other (1) or not (0). Set it to 0 if another plugin already does noblock.",
		_, true, 0.0, true, 1.0);

	/* Options from Bhop 1.2b that were removed. They still exist so an old
	 * bhop.plugin.cfg runs without "Unknown command" lines, but nothing
	 * reads them and they are never written to a new config file. */
	CreateConVar("sm_bhop_autobhop", "0", "Removed in Umbrella Bhop (use sv_autobunnyhopping): ignored.", FCVAR_DONTRECORD);
	CreateConVar("sm_bhop_msg_show", "0", "Removed in Umbrella Bhop: ignored.", FCVAR_DONTRECORD);

	/* An old bhop.plugin.cfg has the line sm_version_bhop "1.2b". The hook
	 * puts the real version back; without FCVAR_NOTIFY that doesn't print
	 * "server_cvar" lines to the console on every map change. */
	g_cvVersion = CreateConVar("sm_version_bhop", PLUGIN_VERSION, "Umbrella Bhop version",
		FCVAR_DONTRECORD | FCVAR_SPONLY);
	g_cvVersion.SetString(PLUGIN_VERSION);
	g_cvVersion.AddChangeHook(OnVersionChanged);

	AutoExecConfig(true, "bhop.plugin");

	g_cvScoutAmmoMax = FindConVar("ammo_762mm_max");

	g_cvEnabled.AddChangeHook(OnActiveCvarChanged);
	g_cvMapPrefixes.AddChangeHook(OnActiveCvarChanged);
	g_cvGravity.AddChangeHook(OnGravityCvarChanged);
	g_cvGravityValue.AddChangeHook(OnGravityCvarChanged);
	g_cvNoBlock.AddChangeHook(OnNoBlockCvarChanged);

	g_smSaved = new StringMap();

	RegConsoleCmd("sm_scout", Cmd_Scout, "Get a scout");
	RegConsoleCmd("sm_s", Cmd_Save, "Save a checkpoint");
	RegConsoleCmd("sm_t", Cmd_Teleport, "Go back to your checkpoint");
	RegConsoleCmd("sm_lowgrav", Cmd_LowGrav, "Get low gravity");
	RegConsoleCmd("sm_normal", Cmd_Normal, "Get normal gravity again");
	RegConsoleCmd("sm_bhop", Cmd_Bhop, "Open the Bhop menu");
	RegConsoleCmd("sm_bhophelp", Cmd_BhopHelp, "Open the Bhop help menu");

	HookEvent("player_spawn", Event_PlayerSpawn);
	HookEvent("player_jump", Event_PlayerJump);

	/* Late load: players already in the game start clean, as if they had
	 * just connected, but they don't get the reminder on this map. */
	for (int client = 1; client <= MaxClients; client++)
	{
		if (IsClientInGame(client))
		{
			ResetClient(client);
			g_bReminded[client] = true;
			OnClientPutInServer(client);
		}
	}
}

public void OnPluginEnd()
{
	RestoreGravityAll();
	RestoreNoBlockAll();
}

public void OnAllPluginsLoaded()
{
	if (FindPluginByFile("bhop.smx") != null)
	{
		LogError("The old Bhop 1.2b plugin (bhop.smx) is also loaded. Remove it: with both loaded every command answers twice.");
	}
}

void OnVersionChanged(ConVar convar, const char[] oldValue, const char[] newValue)
{
	if (!StrEqual(newValue, PLUGIN_VERSION))
	{
		convar.SetString(PLUGIN_VERSION);
	}
}

/* ------------------------------------------------------------------------- */
/* Players                                                                   */
/* ------------------------------------------------------------------------- */

/* Runs on every connection, whether the plugin is active or not, so a new
 * player never keeps anything from the previous one in the slot. */
public void OnClientConnected(int client)
{
	ResetClient(client);
}

public void OnClientPutInServer(int client)
{
	SDKHook(client, SDKHook_OnTakeDamage, OnTakeDamage);
	SDKHook(client, SDKHook_OnTakeDamageAlivePost, OnTakeDamageAlivePost);
}

void ResetClient(int client)
{
	g_bNoBlocked[client]    = false;
	g_bLowGrav[client]      = false;
	g_bReminded[client]     = false;
	g_bSpawnPending[client] = false;
	g_iScoutsUsed[client]   = 0;
	g_bHasCheckpoint[client] = false;
	for (int cmd = 0; cmd < CD_COUNT; cmd++)
	{
		g_fLastUse[client][cmd] = NEVER_USED;
		g_bWarned[client][cmd] = false;
	}
}

/* ------------------------------------------------------------------------- */
/* Active state                                                              */
/* ------------------------------------------------------------------------- */

public void OnMapStart()
{
	GetCurrentMap(g_sMap, sizeof(g_sMap));
	int slash = FindCharInString(g_sMap, '/', true);
	int backslash = FindCharInString(g_sMap, '\\', true);
	if (backslash > slash)
	{
		slash = backslash;
	}
	if (slash != -1)
	{
		strcopy(g_sMap, sizeof(g_sMap), g_sMap[slash + 1]);
	}

	/* Reminder, gravity and the rest are per map. OnClientConnected should
	 * already have cleared them, but this doesn't depend on it. A late load
	 * also calls OnMapStart: then the players in the game keep what
	 * OnPluginStart gave them (already reminded on this map). */
	if (g_bLateLoad)
	{
		g_bLateLoad = false;
	}
	else
	{
		for (int client = 1; client <= MaxClients; client++)
		{
			ResetClient(client);
		}
	}

	/* Checkpoints saved from disconnected players belong to the last map. */
	g_smSaved.Clear();

	/* Nothing was applied on this map yet, so there is nothing to undo. */
	ParsePrefixes();
	g_bActive = g_cvEnabled.BoolValue && IsMapEnabled();
}

public void OnConfigsExecuted()
{
	/* Normally OnMapStart already cleared it after a late load. */
	g_bLateLoad = false;

	/* server.cfg and bhop.plugin.cfg have run: these are the values for this map. */
	ParsePrefixes();
	UpdateActive();

	/* After a late load, players who are already alive get noblock now. */
	ApplyNoBlockAll();
}

void OnActiveCvarChanged(ConVar convar, const char[] oldValue, const char[] newValue)
{
	if (convar == g_cvMapPrefixes)
	{
		ParsePrefixes();
	}
	UpdateActive();
}

void UpdateActive()
{
	bool active = g_cvEnabled.BoolValue && IsMapEnabled();
	if (g_bActive && !active)
	{
		/* Fall damage and slowdowns check g_bActive every time, so only
		 * the gravity has to be put back. Low gravity choices are dropped. */
		RestoreGravityAll();
		RestoreNoBlockAll();
	}
	bool becameActive = !g_bActive && active;
	g_bActive = active;
	if (becameActive)
	{
		ApplyNoBlockAll();
	}
}

void ParsePrefixes()
{
	char list[MAX_PREFIXES * MAX_PREFIX_LENGTH];
	char parts[MAX_PREFIXES][MAX_PREFIX_LENGTH];
	g_cvMapPrefixes.GetString(list, sizeof(list));

	int count = ExplodeString(list, ",", parts, sizeof(parts), sizeof(parts[]));
	g_iPrefixCount = 0;
	for (int i = 0; i < count; i++)
	{
		TrimString(parts[i]);
		if (parts[i][0] != '\0')
		{
			strcopy(g_sPrefixes[g_iPrefixCount++], sizeof(g_sPrefixes[]), parts[i]);
		}
	}
}

bool IsMapEnabled()
{
	if (g_iPrefixCount == 0)
	{
		return true;
	}
	for (int i = 0; i < g_iPrefixCount; i++)
	{
		if (strncmp(g_sMap, g_sPrefixes[i], strlen(g_sPrefixes[i]), false) == 0)
		{
			return true;
		}
	}
	return false;
}

/* ------------------------------------------------------------------------- */
/* Spawns                                                                    */
/* ------------------------------------------------------------------------- */

void Event_PlayerSpawn(Event event, const char[] name, bool dontBroadcast)
{
	int userid = event.GetInt("userid");
	int client = GetClientOfUserId(userid);
	if (client == 0 || g_bSpawnPending[client])
	{
		return;
	}

	/* CS:S also fires player_spawn when a player connects or goes to spectator,
	 * and the life state and team are final only after the spawn. Checking on
	 * the next frame also merges repeated events for one spawn. */
	g_bSpawnPending[client] = true;
	RequestFrame(Frame_CheckSpawn, userid);
}

void Frame_CheckSpawn(int userid)
{
	int client = GetClientOfUserId(userid);
	if (client == 0)
	{
		return;
	}
	g_bSpawnPending[client] = false;

	if (!IsClientInGame(client) || IsClientSourceTV(client) || !IsPlayerAlive(client))
	{
		return;
	}
	int team = GetClientTeam(client);
	if (team != TEAM_T && team != TEAM_CT)
	{
		return;
	}
	OnPlayerAppeared(client);
}

void OnPlayerAppeared(int client)
{
	g_iScoutsUsed[client] = 0;

	if (!g_bActive)
	{
		return;
	}

	/* Off also clears a mark left from before the option was turned off
	 * while this player was dead. */
	SetNoBlock(client, g_cvNoBlock.IntValue != 0);

	if (g_bLowGrav[client])
	{
		SetEntityGravity(client, g_cvGravityValue.FloatValue);
	}

	if (!g_bReminded[client] && !IsFakeClient(client))
	{
		g_bReminded[client] = true;
		Notify(client, "%t", "Reminder", "\x04!bhop\x01", "\x04!bhophelp\x01");
	}
}

/* ------------------------------------------------------------------------- */
/* Gravity                                                                   */
/* ------------------------------------------------------------------------- */

void OnGravityCvarChanged(ConVar convar, const char[] oldValue, const char[] newValue)
{
	if (g_cvGravity.IntValue == 0)
	{
		RestoreGravityAll();
		return;
	}
	if (convar == g_cvGravityValue && g_bActive)
	{
		for (int client = 1; client <= MaxClients; client++)
		{
			if (g_bLowGrav[client] && IsClientInGame(client) && IsPlayerAlive(client))
			{
				SetEntityGravity(client, g_cvGravityValue.FloatValue);
			}
		}
	}
}

/* Normal gravity for everyone this plugin gave low gravity, and forget the choices. */
void RestoreGravityAll()
{
	for (int client = 1; client <= MaxClients; client++)
	{
		if (g_bLowGrav[client])
		{
			g_bLowGrav[client] = false;
			if (IsClientInGame(client))
			{
				SetEntityGravity(client, 1.0);
			}
		}
	}
}

/* ------------------------------------------------------------------------- */
/* Fall damage and slowdowns                                                 */
/* ------------------------------------------------------------------------- */

Action OnTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype)
{
	/* Landing damage comes from the world (attacker and inflictor 0). A map
	 * trigger that uses the fall damage type is its own inflictor, so it
	 * still hurts. */
	if (g_bActive && g_cvNoFallDamage.IntValue != 0
		&& (damagetype & DMG_FALL) && attacker == 0 && inflictor == 0)
	{
		return Plugin_Handled;
	}
	return Plugin_Continue;
}

void OnTakeDamageAlivePost(int victim, int attacker, int inflictor, float damage, int damagetype)
{
	/* The game has just slowed the player down for this hit: undo it. */
	if (g_bActive && g_cvDamageSlowdown.IntValue != 0)
	{
		SetEntPropFloat(victim, Prop_Send, "m_flVelocityModifier", 1.0);
	}
}

/* The landing slowdown in CS:S comes from m_flStamina, which the game sets
 * when a player jumps and lands. Clearing it before every movement tick
 * covers landings without a jump too; the jump event covers the tick of
 * the jump itself. */
public Action OnPlayerRunCmd(int client, int &buttons)
{
	ClearStamina(client);
	return Plugin_Continue;
}

void Event_PlayerJump(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	if (client != 0)
	{
		ClearStamina(client);
	}
}

void ClearStamina(int client)
{
	if (g_bActive && g_cvLandSlowdown.IntValue != 0 && IsPlayerAlive(client))
	{
		SetEntPropFloat(client, Prop_Send, "m_flStamina", 0.0);
	}
}

/* ------------------------------------------------------------------------- */
/* Commands                                                                  */
/* ------------------------------------------------------------------------- */

/* Chat message with the plugin prefix, in the player's language.
 * Use "%t" in format: the translation target is set to the player. */
void Notify(int client, const char[] format, any ...)
{
	char buffer[256];
	SetGlobalTransTarget(client);
	VFormat(buffer, sizeof(buffer), format, 3);
	PrintToChat(client, "%s%s", CHAT_PREFIX, buffer);
}

/* Shared start of every command. When the plugin is inactive it says
 * nothing and lets the command through, so another plugin with the same
 * command name still handles it. */
bool CommandAllowed(int client, Action &result)
{
	if (!g_bActive)
	{
		result = Plugin_Continue;
		return false;
	}
	result = Plugin_Handled;
	if (client == 0)
	{
		ReplyToCommand(client, "[Bhop]: %T", "Only In Game", LANG_SERVER);
		return false;
	}
	return true;
}

/* Cooldown check for one command. Each use that gets past it starts the
 * cooldown again, whatever the command answers. The first blocked try tells
 * the player how long to wait; the next ones during the same wait are silent. */
bool CooldownPasses(int client, int cmd)
{
	/* The current value is used on every check, so changing
	 * sm_bhop_cooldown also applies to waits already running. */
	float cooldown = g_cvCooldown.FloatValue;
	float now = GetEngineTime();
	if (cooldown > 0.0 && now - g_fLastUse[client][cmd] < cooldown)
	{
		if (!g_bWarned[client][cmd])
		{
			g_bWarned[client][cmd] = true;
			int left = RoundToCeil(g_fLastUse[client][cmd] + cooldown - now);
			Notify(client, "%t", "Cooldown", left > 0 ? left : 1);
		}
		return false;
	}
	g_fLastUse[client][cmd] = now;
	g_bWarned[client][cmd] = false;
	return true;
}

Action Cmd_Scout(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result) && CooldownPasses(client, CD_SCOUT))
	{
		DoScout(client);
	}
	return result;
}

Action Cmd_Save(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result))
	{
		DoSave(client);
	}
	return result;
}

Action Cmd_Teleport(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result))
	{
		DoTeleport(client);
	}
	return result;
}

Action Cmd_LowGrav(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result) && CooldownPasses(client, CD_LOWGRAV))
	{
		DoLowGrav(client);
	}
	return result;
}

Action Cmd_Normal(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result) && CooldownPasses(client, CD_NORMAL))
	{
		DoNormal(client);
	}
	return result;
}

/* The actions below are shared by the commands and the menus. Each one
 * checks, in this order: feature disabled, player dead, its own reason. */

void DoScout(int client)
{
	int max = g_cvMaxScout.IntValue;
	if (max <= 0)
	{
		Notify(client, "%t", "Scout Disabled");
		return;
	}
	if (!IsPlayerAlive(client))
	{
		Notify(client, "%t", "Must Be Alive");
		return;
	}

	int primary = GetPlayerWeaponSlot(client, SLOT_PRIMARY);
	if (primary != -1)
	{
		char classname[64];
		GetEntityClassname(primary, classname, sizeof(classname));
		if (StrEqual(classname, "weapon_scout"))
		{
			Notify(client, "%t", "Scout Already");
			return;
		}
	}
	if (g_iScoutsUsed[client] >= max)
	{
		Notify(client, "%t", "Scout Limit", max);
		return;
	}

	/* Take the other primary weapon away instead of leaving it on the ground. */
	if (primary != -1)
	{
		RemovePlayerItem(client, primary);
		RemoveEntity(primary);
	}

	int scout = GivePlayerItem(client, "weapon_scout");
	if (scout == -1)
	{
		return;
	}
	int ammoType = GetEntProp(scout, Prop_Send, "m_iPrimaryAmmoType");
	if (ammoType > 0)
	{
		int reserve = g_cvScoutAmmoMax != null ? g_cvScoutAmmoMax.IntValue : SCOUT_RESERVE_AMMO;
		SetEntProp(client, Prop_Send, "m_iAmmo", reserve, _, ammoType);
	}
	FakeClientCommand(client, "use weapon_scout");

	g_iScoutsUsed[client]++;
	Notify(client, "%t", "Scout Received");
}

void DoSave(int client)
{
	if (!IsPlayerAlive(client))
	{
		Notify(client, "%t", "Must Be Alive");
		return;
	}
	int flags = GetEntityFlags(client);
	if (!(flags & FL_ONGROUND) || GetEntityMoveType(client) == MOVETYPE_LADDER)
	{
		Notify(client, "%t", "Must Be On Ground");
		return;
	}

	GetClientAbsOrigin(client, g_vCheckpoint[client]);
	g_bCheckpointDucked[client] = (flags & FL_DUCKING) != 0
		|| GetEntProp(client, Prop_Send, "m_bDucked") != 0
		|| GetEntProp(client, Prop_Send, "m_bDucking") != 0;
	g_bHasCheckpoint[client] = true;
	Notify(client, "%t", "Checkpoint Saved");
}

void DoTeleport(int client)
{
	if (!IsPlayerAlive(client))
	{
		Notify(client, "%t", "Must Be Alive");
		return;
	}
	if (!g_bHasCheckpoint[client])
	{
		Notify(client, "%t", "No Checkpoint");
		return;
	}

	TeleportEntity(client, g_vCheckpoint[client], NULL_VECTOR, view_as<float>({0.0, 0.0, 0.0}));

	/* Arrive crouched if the checkpoint was saved crouched, so a low spot
	 * doesn't leave the player stuck in the ceiling. Set after the teleport,
	 * before the next movement tick. */
	if (g_bCheckpointDucked[client])
	{
		ForceDuck(client);
	}
	Notify(client, "%t", "Checkpoint Teleported");
}

void ForceDuck(int client)
{
	SetEntProp(client, Prop_Send, "m_bDucked", 1);
	SetEntProp(client, Prop_Send, "m_bDucking", 0);
	SetEntityFlags(client, GetEntityFlags(client) | FL_DUCKING);
	SetEntPropVector(client, Prop_Data, "m_vecViewOffset", view_as<float>({0.0, 0.0, DUCK_VIEW_HEIGHT}));
}

void DoLowGrav(int client)
{
	if (g_cvGravity.IntValue == 0)
	{
		Notify(client, "%t", "Gravity Disabled");
		return;
	}
	if (!IsPlayerAlive(client))
	{
		Notify(client, "%t", "Must Be Alive");
		return;
	}
	g_bLowGrav[client] = true;
	SetEntityGravity(client, g_cvGravityValue.FloatValue);
	Notify(client, "%t", "Low Gravity");
}

void DoNormal(int client)
{
	if (g_cvGravity.IntValue == 0)
	{
		Notify(client, "%t", "Gravity Disabled");
		return;
	}
	g_bLowGrav[client] = false;
	SetEntityGravity(client, 1.0);
	Notify(client, "%t", "Normal Gravity");
}

/* ------------------------------------------------------------------------- */
/* Menus                                                                     */
/* ------------------------------------------------------------------------- */

/* Each item carries an id, never a position: the items depend on the
 * options, and an option can change while a menu is open. */

Action Cmd_Bhop(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result) && CooldownPasses(client, CD_BHOP))
	{
		if (IsPlayerAlive(client))
		{
			ShowBhopMenu(client);
		}
		else
		{
			Notify(client, "%t", "Must Be Alive");
		}
	}
	return result;
}

Action Cmd_BhopHelp(int client, int args)
{
	Action result;
	if (CommandAllowed(client, result) && CooldownPasses(client, CD_HELP))
	{
		ShowHelpMenu(client);
	}
	return result;
}

void AddTranslatedItem(Menu menu, int client, const char[] info, const char[] phrase)
{
	char text[128];
	Format(text, sizeof(text), "%T", phrase, client);
	menu.AddItem(info, text);
}

Menu BuildBhopMenu(int client)
{
	Menu menu = new Menu(MenuHandler_Bhop);
	menu.SetTitle("%T\n ", "Menu Title", client);
	if (g_cvMaxScout.IntValue > 0)
	{
		AddTranslatedItem(menu, client, "scout", "Menu Scout");
	}
	AddTranslatedItem(menu, client, "save", "Menu Save");
	AddTranslatedItem(menu, client, "tele", "Menu Teleport");
	if (g_cvGravity.IntValue != 0)
	{
		AddTranslatedItem(menu, client, "lowgrav", "Menu Low Gravity");
		AddTranslatedItem(menu, client, "normal", "Menu Normal Gravity");
	}
	AddTranslatedItem(menu, client, "help", "Menu Help");
	menu.ExitButton = true;
	return menu;
}

void ShowBhopMenu(int client)
{
	BuildBhopMenu(client).Display(client, MENU_TIME_FOREVER);
}

int MenuHandler_Bhop(Menu menu, MenuAction action, int client, int item)
{
	if (action == MenuAction_End)
	{
		delete menu;
	}
	else if (action == MenuAction_Select)
	{
		/* Inactive: the plugin does nothing at all, and the menu stays closed. */
		if (!g_bActive || !IsClientInGame(client))
		{
			return 0;
		}
		char info[16];
		menu.GetItem(item, info, sizeof(info));

		if (StrEqual(info, "help"))
		{
			/* Same cooldown as !bhophelp. When blocked, the Bhop menu comes back. */
			if (CooldownPasses(client, CD_HELP))
			{
				ShowHelpMenu(client);
			}
			else if (IsPlayerAlive(client))
			{
				ShowBhopMenu(client);
			}
			return 0;
		}
		/* Menu actions share the cooldown of their command. */
		if (StrEqual(info, "scout"))
		{
			if (CooldownPasses(client, CD_SCOUT))
			{
				DoScout(client);
			}
		}
		else if (StrEqual(info, "save"))
		{
			DoSave(client);
		}
		else if (StrEqual(info, "tele"))
		{
			DoTeleport(client);
		}
		else if (StrEqual(info, "lowgrav"))
		{
			if (CooldownPasses(client, CD_LOWGRAV))
			{
				DoLowGrav(client);
			}
		}
		else if (StrEqual(info, "normal"))
		{
			if (CooldownPasses(client, CD_NORMAL))
			{
				DoNormal(client);
			}
		}

		if (IsPlayerAlive(client))
		{
			ShowBhopMenu(client);
		}
	}
	return 0;
}

Menu BuildHelpMenu(int client)
{
	Menu menu = new Menu(MenuHandler_Help);
	menu.SetTitle("%T\n ", "Help Title", client);
	if (g_cvMaxScout.IntValue > 0)
	{
		menu.AddItem("scout", "!scout");
	}
	menu.AddItem("save", "!s");
	menu.AddItem("tele", "!t");
	if (g_cvGravity.IntValue != 0)
	{
		menu.AddItem("lowgrav", "!lowgrav");
		menu.AddItem("normal", "!normal");
	}
	menu.ExitButton = true;
	return menu;
}

void ShowHelpMenu(int client)
{
	BuildHelpMenu(client).Display(client, MENU_TIME_FOREVER);
}

int MenuHandler_Help(Menu menu, MenuAction action, int client, int item)
{
	if (action == MenuAction_End)
	{
		delete menu;
	}
	else if (action == MenuAction_Select)
	{
		if (!g_bActive || !IsClientInGame(client))
		{
			return 0;
		}
		char info[16];
		menu.GetItem(item, info, sizeof(info));

		if (!CooldownPasses(client, CD_HELPITEM))
		{
			info[0] = '\0'; /* blocked: just show the help menu again */
		}

		if (StrEqual(info, "scout"))
		{
			int max = g_cvMaxScout.IntValue;
			if (max > 0)
			{
				Notify(client, "%t", "Help Scout", max);
			}
			else
			{
				Notify(client, "%t", "Scout Disabled");
			}
		}
		else if (StrEqual(info, "save"))
		{
			Notify(client, "%t", "Help Save");
		}
		else if (StrEqual(info, "tele"))
		{
			Notify(client, "%t", "Help Teleport");
		}
		else if (StrEqual(info, "lowgrav") || StrEqual(info, "normal"))
		{
			if (g_cvGravity.IntValue == 0)
			{
				Notify(client, "%t", "Gravity Disabled");
			}
			else
			{
				Notify(client, "%t", StrEqual(info, "lowgrav") ? "Help Low Gravity" : "Help Normal Gravity");
			}
		}
		ShowHelpMenu(client);
	}
	return 0;
}

/* ------------------------------------------------------------------------- */
/* Noblock                                                                   */
/* ------------------------------------------------------------------------- */

void SetNoBlock(int client, bool on)
{
	if (on)
	{
		SetEntProp(client, Prop_Data, "m_CollisionGroup", COLLISION_NOBLOCK);
		g_bNoBlocked[client] = true;
	}
	else if (g_bNoBlocked[client])
	{
		/* Only players this plugin put in noblock get their collision back. */
		SetEntProp(client, Prop_Data, "m_CollisionGroup", COLLISION_PLAYER);
		g_bNoBlocked[client] = false;
	}
}

void ApplyNoBlockAll()
{
	bool on = g_bActive && g_cvNoBlock.IntValue != 0;
	for (int client = 1; client <= MaxClients; client++)
	{
		/* Turning on: only alive players. Turning off: also the dead ones
		 * this plugin marked, so nobody respawns still in noblock. */
		if (IsClientInGame(client) && (IsPlayerAlive(client) || !on))
		{
			SetNoBlock(client, on);
		}
	}
}

void RestoreNoBlockAll()
{
	for (int client = 1; client <= MaxClients; client++)
	{
		if (g_bNoBlocked[client] && IsClientInGame(client))
		{
			SetNoBlock(client, false);
		}
		g_bNoBlocked[client] = false;
	}
}

void OnNoBlockCvarChanged(ConVar convar, const char[] oldValue, const char[] newValue)
{
	ApplyNoBlockAll();
}

/* ------------------------------------------------------------------------- */
/* Checkpoints saved across a reconnect                                      */
/* ------------------------------------------------------------------------- */

/* Key for saving a player's checkpoint: their validated SteamID. Bots,
 * players Steam hasn't validated and the shared LAN id get none. */
bool GetSaveKey(int client, char[] key, int maxlen)
{
	if (IsFakeClient(client))
	{
		return false;
	}
	if (!GetClientAuthId(client, AuthId_Steam2, key, maxlen, true))
	{
		return false;
	}
	return !StrEqual(key, "STEAM_ID_LAN") && !StrEqual(key, "BOT");
}

public void OnClientDisconnect(int client)
{
	char key[64];
	if (g_bHasCheckpoint[client] && GetSaveKey(client, key, sizeof(key)))
	{
		float data[4];
		data[0] = g_vCheckpoint[client][0];
		data[1] = g_vCheckpoint[client][1];
		data[2] = g_vCheckpoint[client][2];
		data[3] = g_bCheckpointDucked[client] ? 1.0 : 0.0;
		g_smSaved.SetArray(key, data, sizeof(data));
	}
}

public void OnClientAuthorized(int client, const char[] auth)
{
	char key[64];
	float data[4];
	if (GetSaveKey(client, key, sizeof(key)) && g_smSaved.GetArray(key, data, sizeof(data)))
	{
		g_vCheckpoint[client][0] = data[0];
		g_vCheckpoint[client][1] = data[1];
		g_vCheckpoint[client][2] = data[2];
		g_bCheckpointDucked[client] = data[3] != 0.0;
		g_bHasCheckpoint[client] = true;
		g_smSaved.Remove(key);
	}
}
