import traceback,sys
try:
    exec(open("pph.py").read())
except Exception:
    traceback.print_exc()
    open("out.log","a").write(traceback.format_exc())
