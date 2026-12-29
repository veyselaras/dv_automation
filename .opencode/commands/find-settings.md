---
description: "Finds the [VERIFY] values of settings.sh in the Makefile. Usage: /find-settings"
agent: drafter
---
Find the right value in this project for the settings marked [VERIFY] in `settings.sh`. Do not change any file, write the result as your answer.

Read first: `settings.sh`, `Makefile`, the files the Makefile includes, the script called by the `sim_debug` target, the `.do`, `.tcl` and `.f` files.

What to find:
1. RUN_CMD: which make variable is connected to `-sv_seed` in the `vsim` call? If there is none, a seed cannot be given today: write which line needs what.
2. SIM_LOG: does the simulation log go to the screen, or to a file with `-l` or `-logfile`? If it is a file, write its path with @TEST@ and @SEED@.
3. WAVE_FILE: path of the `-wlf` file or of the default wave file.
4. RTL_DIRS and TB_DIRS: folders of the files in the compile list. OLD_TESTS: the folders among them with the test classes.
5. HIERARCHY: name of the top testbench module, name of the DUT instance in it, and name of the env variable in the base test.
6. Does `make sim_debug` without TEST_NAME only compile, or does it also run a default test?
7. In which folder is the `work` library created?
8. VIP_DIRS: where is the VIP installed? Look for include directories outside the project, for `-mvchome` in the `vsim` call, for `MvcHome` in `modelsim.ini`, and for the environment variables behind them. Name the folders with documents, sources and examples of the protocols this project uses, as far as you can see them with `glob`.

Format of the answer: first the lines to paste into `settings.sh`, each ending with `# source: file:line`. Then one sentence each for 1, 6 and 7.
Do not write a value you did not see in a file, write `NOT FOUND: <setting>`.

Answer in Turkish.
