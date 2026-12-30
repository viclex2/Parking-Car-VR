from edif_h import *
import zlib
Zg=np.clip((Z-650+90)/500*65535,0,65535).astype(np.uint16)[::-1];open('/home/claude/game/assets/granada_alturas.bin','wb').write(zlib.compress(Zg.tobytes(),9))
