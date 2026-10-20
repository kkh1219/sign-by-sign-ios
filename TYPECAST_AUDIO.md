# Typecast audio for the prototype

The prototype includes 20 locally stored MP3 clips in `assets/audio/typecast/`. They were generated with the Typecast **은경** voice (`tc_6a7446c19f2d7dfed990a900`) using `ssfm-v30`. `design.html` plays these files for both manual playback and optional automatic playback on the meaning screen. Playback works offline.

The generator is `scripts/generate-typecast-audio.mjs`. It uses the official `@neosapience/typecast-js` SDK, keeps `source=api-page` and `generated_by=codex` in the SDK client options, and reads the API key only from the Node process environment. The API key is not stored in the HTML, script, or audio metadata by this integration.

To regenerate clips after changing card text, set `TYPECAST_API_KEY` in the shell and run:

```sh
npm install
npm run audio:typecast
```

The script checks that each Korean phrase matches the card manifest, preserves existing valid MP3s, and switches the HTML to Typecast only after all 20 files exist. The voice ID marker in the output directory prevents accidental mixing of voices.
