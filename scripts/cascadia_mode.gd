extends RefCounted
## The campaign owns gameplay and persistence. The legacy road harness is
## still supported for developers but cannot replace the shipped campaign.
static var connected: bool = OS.has_feature("cascadia_world") or "--connected-campaign" in OS.get_cmdline_user_args()
static var preview: bool = not connected and (OS.has_feature("cascadia_assembly") or "--cascadia-assembly" in OS.get_cmdline_user_args())
static var regional: bool = connected or preview
