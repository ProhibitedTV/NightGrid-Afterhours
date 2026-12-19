extends RefCounted
## Selected at boot, before a world exists. Retained across scene reloads.
static var regional: bool = OS.has_feature("cascadia_assembly") or "--cascadia-assembly" in OS.get_cmdline_user_args()
