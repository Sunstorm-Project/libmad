# Libmad testing

The first Sunstorm package installed with dependency checks enabled on
an emulated Solaris 7 SPARCstation 4 and passed `pkgchk`. A client
linked against the installed library decoded a 44.1 kHz mono MP3 tone
into nonzero PCM samples.

Generate the test input with FFmpeg on a build host.

```sh
ffmpeg -f lavfi -i 'sine=frequency=440:duration=0.2:sample_rate=44100' \
    -c:a libmp3lame -b:a 64k -write_xing 0 -id3v2_version 0 tone.mp3
```

Copy `tone.mp3` to the Solaris target. From the repository root, compile
the client with native GCC and run it against the installed library.

```sh
gcc -I/opt/sst/include -L/opt/sst/lib -Wl,-R,/opt/sst/lib \
    -o libmad-smoke tests/sunstorm-libmad-smoke.c -lmad
./libmad-smoke tone.mp3
```
