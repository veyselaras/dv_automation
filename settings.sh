# shellcheck shell=bash disable=SC2034
# settings.sh: EVERYTHING THAT IS SPECIFIC TO THE PROJECT IS HERE. The other scripts need no change.
# Lines marked [VERIFY] are guesses. Correct them for the Makefile of the project; the /find-settings command helps.

# --- Compile and run --------------------------------------------------------
COMPILE_CMD='make sim_debug'
RUN_CMD='make sim_debug TEST_NAME=@TEST@ SEED=@SEED@'   # [VERIFY] name of the seed parameter
                        # If there is a target that runs without compiling, use it; otherwise 3 seeds compile 3 times
SEEDS='1 2 3'
SIM_LOG=''              # [VERIFY] path of the log if it goes to a file and not to the screen, e.g. 'sim/@TEST@_@SEED@.log'
WAVE_FILE=''            # [VERIFY] e.g. 'vsim.wlf'. Deleted when the test passes, moved to log/<tc>/ when it fails
COMPILE_TIMEOUT=3600    # seconds
SIM_TIMEOUT=3600        # seconds per seed

# --- Folders and names ------------------------------------------------------
RTL_DIRS='rtl'          # [VERIFY] separate with spaces if there are several: 'rtl ip/src'
TB_DIRS='tb'            # [VERIFY] separate with spaces if there are several. tb/dv_common must be inside one of them
HIERARCHY='dut tb_top env'      # [VERIFY] names a test must not reach into with a dot: DUT instance, testbench top, env
REQ_PATTERN='REQ-[A-Za-z0-9_-]+'  # [VERIFY] format of the requirement IDs

NO_TEST=''              # requirements that are not verified by a test: a grep -E pattern for the extra columns of the RS (req/<ID>.extra),
                        # e.g. '^Method: (Analysis|Inspection)'. They get no test case and are not reported as missing in the VP
OLD_TESTS=''            # [VERIFY] folders of the existing tests, e.g. 'tb/tests'. The code of a test of the VP is looked up there by its name

VIP_DIRS=''             # [VERIFY] folders of the VIPs: documents (PDF, HTML), sources, examples, e.g. '/tools/qvip/docs /tools/qvip/examples/axi4'.
                        # tools/vip.sh index makes them searchable for the model
VIP_ONLY=''             # if VIP_DIRS is a large installation: only files with one of these words in their path, e.g. 'axi4 uart common'

# --- Library of interfaces: what was tested once is remembered for the next project -----------------
LIBRARY=''              # [VERIFY] a folder that all your projects can reach, e.g. '/shared/dv_library'. Accepted tests are stored there with their
                        # requirement and used again when a requirement like it comes. Empty: every project starts from zero
PROJECT=''              # name of this project in the library. Empty: the name of the project folder
INTERFACES=''           # only if tools/library.sh compare puts requirements under a wrong name: 'health=status,telemetry' (name=word,word)
LIBRARY_SIMILAR=60      # %: a requirement that has less in common with every text in the library is NEW
LIBRARY_APPLY=2         # from this many accepted places on, a requirement with the same text gets its test without the model. 0: never

CHECKER_RUN_CMD=''      # tools/checker_test.sh: only if a test without the environment is slow or does not start in the normal testbench. A command that
                        # simulates the module dv_checker_top (tb/dv_common/dv_checker_top.sv in the compile list), with @TEST@ and @SEED@
CHECKER_BASE='dv_checker_test'   # only if checkers take another type than packet_txn or bus_txn, see tb/dv_common/dv_checker_test.svh

GUARD_EXCLUDE=''        # if the build itself writes files below rtl/ or tb/: a grep pattern, e.g. 'tb/gen/[^ ]*'

# --- Language ---------------------------------------------------------------
UI_LANG='tr'            # language of the messages on the screen: tr or en. Files are always written in English
LANG_ALLOW=''           # words the language check must accept, separated with spaces (e.g. names of registers and signals)

# --- AI ---------------------------------------------------------------------
OPENCODE='opencode'
MODEL=''                # [VERIFY] e.g. 'local/deepseek'. If empty, the model in opencode.json is used
OPENCODE_JSON='opencode.json'   # the scripts send nothing to a model while this file allows a model outside the company or sharing
MODEL_HOST=''           # only if the address of your model server is not a private one (10.x, 172.16-31.x, 192.168.x): its host name
AI_TIMEOUT=2400         # seconds, upper limit for writing one test
AI_RETRIES=3            # attempts while the model is busy
AI_RETRY_WAIT=300       # seconds between attempts

# --- Nightly run ------------------------------------------------------------
NIGHT_LIMIT=10          # new tests per night
QUEUE_LIMIT=15          # no new test is written while this many tests wait in review
STOP_AT=''              # e.g. '07:00': no new test is started after this time
MIN_FREE_MB=2000        # the night stops when less is free on the disk of the project: a full disk leaves damaged files. In a virtual machine look at the disk
                        # of the host, too: its file grows there

# --- If OpenCode is outside the VM ------------------------------------------
VM_SSH=''               # e.g. 'dv@192.168.56.10'. If empty, commands run on this machine (recommended)
VM_DIR=''               # path of the project inside the VM (must be the same shared folder)

# --- Other ------------------------------------------------------------------
PERSON=''               # name written into approval and acceptance records. If empty, the login name
CSV_SEP=';'             # Excel with Turkish regional settings expects ';'
LICENSE_PATTERN='Unable to checkout|Failure to obtain.*license|Invalid license|[Ll]icense (request|checkout).*(failed|denied)|No such feature exists'
LICENSE_QUEUE='licenses are currently in use|request has been queued'      # all are in use and the tool waits for one. A problem only if none comes in time
