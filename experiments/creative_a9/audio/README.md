# Experimental audio generation

Use the [A.9 replay](../README.md#rebuild) to reproduce and validate all three music WAVs and seven sound effects against the original hashes. Its outputs live in `../build/cozy_audio/` and `../build/cozy_sfx/`.

For audio-only work with Python 3.13.5, install the dependencies from this directory's `requirements.txt`, then run `python generate_audio.py` and `python generate_sfx.py`. These standalone commands write WAVs into this directory. C is the selected style, and `C_cozy_retro_hibrido.wav` remains an audition candidate. The cloud replay verified PCM format, duration, channel counts, and headroom. Listen for loop seams and assess in Godot Web on a phone before promotion.
