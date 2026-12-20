#!/usr/bin/env bash
set -euo pipefail

MG5_DIR="$PWD/MG5_aMC_v3_5_11"

echo "Checking Conda..."
if ! command -v conda >/dev/null 2>&1; then
    echo "ERROR: Conda is not available in PATH."
    exit 1
fi

if [[ ! -x "$MG5_DIR/bin/mg5_aMC" ]]; then
    echo "ERROR: MadGraph not found at $MG5_DIR. Run this from TtbarResonanceStudies."
    exit 1
fi

CONDA_BASE="$(conda info --base)"
source "$CONDA_BASE/etc/profile.d/conda.sh"

# Versions known to work together (see mc_gen_environment.yaml).
ENV_FILE="$PWD/mc_gen_environment.yaml"
EXPECTED_PYTHIA8="8.312"
EXPECTED_PY8_INTERFACE="1.3"
EXPECTED_DELPHES="3.5.1"

echo "Creating or updating the mc_gen environment from $ENV_FILE..."
if conda env list | awk '$1 == "mc_gen" { found=1 } END { exit !found }'; then
    conda env update -n mc_gen -f "$ENV_FILE"
else
    conda env create -n mc_gen -f "$ENV_FILE"
fi
# The compilers' activation scripts read unset variables, which set -u rejects.
set +u
conda activate mc_gen
set -u

echo "Installing the Pythia8 interface and Delphes into MadGraph..."
# Remove old builds so everything is rebuilt against the pinned Pythia8 and ROOT.
rm -rf "$MG5_DIR/HEPTools/MG5aMC_PY8_interface" "$MG5_DIR/Delphes"
commands_file="$(mktemp)"
trap 'rm -f "$commands_file"' EXIT
printf 'set pythia8_path %s \ninstall mg5amc_py8_interface\ninstall Delphes\n' \
    "$CONDA_PREFIX" > "$commands_file"
"$MG5_DIR/bin/mg5_aMC" "$commands_file"

# conda's HepMC2 cannot store named weights, so the interface built above writes
# a full copy of every event for each systematic weight (up to 20 HepMC files).
# Rebuild it against MadGraph's patched HepMC2 so each job writes one HepMC file
# with all weights attached to every event.
echo "Building MadGraph's patched HepMC2..."
HEPMC2_VERSION="2.06.09"
HEPMC2_DIR="$MG5_DIR/HEPTools/hepmc"
PY8_IF_DIR="$MG5_DIR/HEPTools/MG5aMC_PY8_interface"
hepmc_build="$(mktemp -d)"
trap 'rm -f "$commands_file"; rm -rf "$hepmc_build"' EXIT
rm -rf "$HEPMC2_DIR"
curl -sfL -o "$hepmc_build/hepmc$HEPMC2_VERSION.tgz" \
    "http://madgraph.phys.ucl.ac.be/Downloads/hepmc$HEPMC2_VERSION.tgz"
(cd "$hepmc_build" && bash "$MG5_DIR/HEPTools/HEPToolsInstallers/installHEPMC2.sh" \
    "$HEPMC2_DIR" "$HEPMC2_VERSION" "$hepmc_build/hepmc$HEPMC2_VERSION.tgz" \
    > "$hepmc_build/hepmc_install.log" 2>&1) \
    || { tail -20 "$hepmc_build/hepmc_install.log"; echo "ERROR: HepMC2 build failed."; exit 1; }

echo "Checking that the patched HepMC2 supports named weights..."
"${CXX:-g++}" -w "$MG5_DIR/HEPTools/HEPToolsInstallers/test-hepmc2hack.cc" \
    -I"$HEPMC2_DIR/include" "$HEPMC2_DIR/lib/libHepMC.a" -o "$hepmc_build/test-hepmc2hack" \
    || { echo "ERROR: patched HepMC2 does not support named weights."; exit 1; }

echo "Rebuilding MG5aMC_PY8_interface with named weights (HEPMC2HACK)..."
# The patched HepMC2 headers must come first: conda's include dir has an unpatched copy.
"${CXX:-g++}" "$PY8_IF_DIR/MG5aMC_PY8_interface.cc" -o "$PY8_IF_DIR/MG5aMC_PY8_interface" \
    -DHEPMC2HACK -I"$HEPMC2_DIR/include" -I"$CONDA_PREFIX/include" \
    -O2 -std=c++11 -fPIC -pthread -DGZIP -w \
    -L"$CONDA_PREFIX/lib" -Wl,-rpath,"$CONDA_PREFIX/lib" -lpythia8 -lz -ldl \
    "$HEPMC2_DIR/lib/libHepMC.a"

echo "Checking ROOT..."
python -c 'import ROOT; print("ROOT", ROOT.gROOT.GetVersion())'

echo "Checking versions..."
check_version() {
    if [[ "$2" != "$3" ]]; then
        echo "ERROR: $1 version is '$2', expected '$3'."
        exit 1
    fi
    echo "  $1 $2 OK"
}
check_version "Pythia8" "$(pythia8-config --version)" "$EXPECTED_PYTHIA8"
check_version "Pythia8 used by MG5aMC_PY8_interface" \
    "$(cat "$PY8_IF_DIR/PYTHIA8_VERSION_ON_INSTALL")" "$EXPECTED_PYTHIA8"
# MadGraph downloads the interface and Delphes from "latest" links, so their
# versions cannot be pinned in advance; fail here if they change.
check_version "MG5aMC_PY8_interface" \
    "$(cat "$PY8_IF_DIR/VERSION")" "$EXPECTED_PY8_INTERFACE"
check_version "Delphes" \
    "$(head -1 "$MG5_DIR/Delphes/CHANGELOG" | tr -d ':[:space:]')" "$EXPECTED_DELPHES"
# grep -c instead of grep -q: an early exit would fail the pipe under pipefail.
if nm -C "$PY8_IF_DIR/MG5aMC_PY8_interface" \
        | grep -c "WeightContainer::push_back(double const&, std::" > /dev/null; then
    echo "  MG5aMC_PY8_interface named weights OK"
else
    echo "ERROR: MG5aMC_PY8_interface was not built with named-weight support."
    exit 1
fi

echo "Done. Pythia8, its MadGraph interface, and Delphes are ready."
