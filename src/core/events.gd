extends Node
## Barramento global de sinais (autoload "Events"). Sistemas se comunicam por aqui,
## sem referências diretas entre telas.

signal currencies_changed
signal profile_changed
signal toast(text: String, kind: String)
signal screen_requested(screen: String, args: Dictionary)
signal part_merged(cat: String, level: int)
signal settings_changed
signal missions_changed
signal reward_granted(reward: Dictionary, source: String)
