#!/bin/bash
# Setup the necessary ATLAS environment.
source ${ATLAS_LOCAL_ROOT_BASE}/user/atlasLocalSetup.sh

# Arguments: the first argument is the random seed, the second argument is the job option file.
PROCESS=${1} # This is the random seed for MadGraph.
OUTPUT_DIR_NAME=${2} # This is the name of the output directory to store results.
JOBOPTION=${3} # This is the job option file to use.
COUPLING=${4} # This is the coupling value to set in the job option file.
MASS=${5} # This is the mass value to set in the job option file.
DETECTOR=${6} # This is the detector level to set in the job option file.
echo "TtbarEventGeneration::INFO: Job started with PROCESS=${PROCESS}, JOBOPTION=${JOBOPTION}, COUPLING=${COUPLING}, MASS=${MASS}, DETECTOR=${DETECTOR}"

BASE_PATH=/home/hughesa/dip_hunting/TtbarResonanceStudies/
OUTPUT_DATADIR=/data/hughesa/DelphesOutputs25k/
PYTHIA_CARD_PATH=${BASE_PATH}/Generate/custom_pythia_cards/pythia8_card_allhad.dat
DELPHES_CARD_PATH=${BASE_PATH}/MG5_aMC_v3_5_11/Delphes/cards/delphes_card_ATLAS.tcl
mkdir -p ${OUTPUT_DATADIR} # create the output directory if it doesn't exist
echo "TtbarEventGeneration::INFO: Output data directory is ${OUTPUT_DATADIR}"
echo "TtbarEventGeneration::INFO: Source code base path is ${BASE_PATH}"

STEERINGFILE=${BASE_PATH}/Generate/JobOptions/${JOBOPTION}
# create a new steering file for each random seed
NEW_STEERINGFILE=${JOBOPTION}${PROCESS}_CE${COUPLING}_M${MASS}
echo "TtbarEventGeneration::INFO: Making steering file replacements in ${NEW_STEERINGFILE}"
sed "s|REPLACESEED|${PROCESS}|g" ${STEERINGFILE} > ${NEW_STEERINGFILE}
sed -i "s|REPLACEOUTPUT|output${PROCESS}|g" ${NEW_STEERINGFILE}
sed -i "s|REPLACE_COUPLING|${COUPLING}|g" ${NEW_STEERINGFILE}
sed -i "s|REPLACE_MASS|${MASS}|g" ${NEW_STEERINGFILE}

# Run MadGraph and copy the custom helas routines
echo "TtbarEventGeneration::INFO: Running MadGraph and copying custom HELAS routines."
cp -r ${BASE_PATH}/Custom_HELAS/ .
${BASE_PATH}/MG5_aMC_v3_5_11/bin/mg5_aMC -f ${NEW_STEERINGFILE}

# Create the output directory for this job if it doesn't exist.
mkdir -p ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}

# Check if the detector level is 0 (parton level) and run pythia and delphes if not.
if [ "${DETECTOR}" = "0" ]; then
    # Move the results and steering file of parton decay to the output directory.
    echo "TtbarEventGeneration::INFO: MadGraph finished. Copying output files."
    mv output${PROCESS}/Events/run_01/unweighted_events.lhe.gz ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}/unweighted_events_${PROCESS}.lhe.gz
    gunzip -f ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}/unweighted_events_${PROCESS}.lhe.gz
    mv ${NEW_STEERINGFILE} ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}/steering${PROCESS}

else  
    # Check if Interference process and assign colour flow if necessary.
    if [ "${JOBOPTION}" = "INTERFERENCE" ]; then
        # Correct colour flow assignment for interference process
        echo "TtbarEventGeneration::INFO: Assigning colour flow to LHE file for Interference process."
        cp ${BASE_PATH}/Generate/colour_assignment.py .
        python3 colour_assignment.py output${PROCESS}/Events/run_01/unweighted_events.lhe.gz output${PROCESS}/Events/run_01/unweighted_events_coloured.lhe.gz
        mv output${PROCESS}/Events/run_01/unweighted_events_coloured.lhe.gz output${PROCESS}/Events/run_01/unweighted_events.lhe.gz
    fi
    # Copy the Pythia and Delphes cards to the process directory.
    echo "TtbarEventGeneration::INFO: Copying Pythia and Delphes cards."
    cp "${PYTHIA_CARD_PATH}"  output${PROCESS}/Cards/pythia8_card.dat
    cp "${DELPHES_CARD_PATH}" output${PROCESS}/Cards/delphes_card.dat
    # Run Pythia and Delphes through madevent with the new steering file.
    echo "TtbarEventGeneration::INFO: Running Pythia and Delphes."
    ./output${PROCESS}/bin/madevent pythia8 run_01 < /dev/null
    
    # Move the results and steering files to the output directory.
    echo "TtbarEventGeneration::INFO: Pythia and Delphes finished. Copying output files."
    mv output${PROCESS}/Events/run_01/tag_1_delphes_events.root ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}/${OUTPUT_DIR_NAME}_${PROCESS}.root
    mv ${NEW_STEERINGFILE} ${OUTPUT_DATADIR}/${OUTPUT_DIR_NAME}/steering${PROCESS}
fi


echo "TtbarEventGeneration::INFO: Finished copying output files."

# Exit message.
echo "TtbarEventGeneration::INFO: Finished running. Exiting."