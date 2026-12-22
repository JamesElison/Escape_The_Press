# platform.gd
extends Node

# Coloque true para simular a versão web rodando pelo editor
const FORCE_WEB_IN_EDITOR := false

var is_web: bool = OS.has_feature("web") or (OS.has_feature("editor") and FORCE_WEB_IN_EDITOR)
var is_linux: bool = OS.has_feature("linux") or OS.has_feature("x11") or OS.has_feature("bsd")
var has_ads: bool = not is_web and not is_linux
var has_billing: bool = not is_web and not is_linux
