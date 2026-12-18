; Standalone PSID build of the music player (#72): entry points for SID players.
        .import mus_init, mus_play
        .segment "JUMPS"
        jmp mus_init
        jmp mus_play
