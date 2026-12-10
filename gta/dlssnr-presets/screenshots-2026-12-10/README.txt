LarpCity DLSSNR screenshot reference
Captured 2026-12-10 in LarpCity v1.3.0-linux.

Start with model-comparison.jpg, pass-comparison.jpg, and tuned-gameplay.png.
The final ReShade panel is shown in verified-final-controls.png. The final
settings and INI values are in ../LarpCity-realism-settings.txt. The file
original-ReShade.ini records the settings from before tuning.

Original screenshot groups
01-models: Off and Models A, B, and C. The three models use full resolution,
           one pass, 34% overall intensity, 75% structure, 85% local tone,
           and 55% skin structure.
02-passes: One, two, and three passes at dusk with 34% intensity. The separate
           two/four/two sequence uses the final intensity and skin settings.
03-original-vs-tuned: Original and selected profiles from the same camera view.
04-intensity: 25%, 39%, and 60% overall intensity with the other final settings.
05-tone-curve: Knee and Reinhard with the other final settings.

For the next comparison, use the saved preset as the baseline. Keep the camera,
resolution, and lighting fixed where possible. Capture baseline, variant, then
baseline again. Inspect asphalt cracks and grain, then skin, hair, beard, and
clothing at the same crop and zoom. The original runs had live idle animation
and changing daylight, so differences in pose and lighting are visible.
