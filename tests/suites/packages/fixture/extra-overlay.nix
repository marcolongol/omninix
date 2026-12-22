# An extra overlay given as a file rather than a function.
_final: prev: {omninixOrder = (prev.omninixOrder or []) ++ ["path"];}
