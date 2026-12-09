#include <stdio.h>
#include <string.h>
#include <mad.h>

int main(int argc, char **argv)
{
    unsigned char input[32768];
    struct mad_stream stream;
    struct mad_frame frame;
    struct mad_synth synth;
    size_t length;
    unsigned int attempt;
    FILE *file;

    if (argc != 2 || (file = fopen(argv[1], "rb")) == NULL)
        return 1;
    length = fread(input, 1, sizeof input - MAD_BUFFER_GUARD, file);
    if (ferror(file) || !feof(file) || length == 0) {
        fclose(file);
        return 1;
    }
    fclose(file);
    memset(input + length, 0, MAD_BUFFER_GUARD);

    mad_stream_init(&stream);
    mad_frame_init(&frame);
    mad_synth_init(&synth);
    mad_stream_buffer(&stream, input, length + MAD_BUFFER_GUARD);

    for (attempt = 0; attempt < 64; ++attempt) {
        unsigned int sample;
        if (mad_frame_decode(&frame, &stream) != 0) {
            if (MAD_RECOVERABLE(stream.error))
                continue;
            break;
        }
        mad_synth_frame(&synth, &frame);
        if (synth.pcm.samplerate != 44100 || synth.pcm.channels != 1)
            break;
        for (sample = 0; sample < synth.pcm.length; ++sample) {
            if (synth.pcm.samples[0][sample] != 0) {
                mad_frame_finish(&frame);
                mad_stream_finish(&stream);
                puts("PASS: libmad decoded 44.1 kHz mono MP3 to nonzero PCM");
                return 0;
            }
        }
    }
    mad_frame_finish(&frame);
    mad_stream_finish(&stream);
    return 1;
}
