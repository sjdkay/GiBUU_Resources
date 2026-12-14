#!/bin/bash

# Validate number input arguments
if [ "$#" -ne 2 ] && [ "$#" -ne 3 ]; then
    echo "Usage: RunGiBUU_Viking.sh <job_card_path> <num_runs> [run_num_offset]" >&2
    exit 1
fi

Base_Job_Card_Path="$1"
Num_Runs="$2"
# Ensure job card exists
if [ ! -f "$Base_Job_Card_Path" ]; then
    echo "Error: Job card file path '$Base_Job_Card_Path' not found." >&2
    exit 1
fi

# Ensure Num_Runs is a positive integer
if ! [[ "$Num_Runs" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: Number of runs must be a positive integer." >&2
    exit 1
fi

if [ "$#" -eq 3 ]; then
    Offset="$3" # This is for running on Viking nodes, add an offset number to make sure folders are not overwritten, NOT a require parameter
    if ! [[ "$Offset" =~ ^[0-9]+$ ]]; then
	echo "Error: Run number offset must be 0 or a positive integer." >&2
	exit 1
    fi
else
    Offset=0
fi

# Get absolute path and filename of provided job card
Base_Job_Card_ABS_Path="$(realpath "$Base_Job_Card_Path")"
Base_Job_Card_Filename="$(basename "$Base_Job_Card_ABS_Path")"
Base_Job_Card_Basename="${Base_Job_Card_Filename%.job}" # Strip .job from end of filename

# Get GiBUU install directory on Viking
GiBUU_Dir="/mnt/longship/projects/pet-hadron-2019/sjdkay/GiBUU/release/testRun"

echo "Running ${Num_Runs} versions of ${Base_Job_Card_Filename}. Output will be stored in individual directories for each file under /mnt/longship/projects/pet-hadron-2019/${USER}/GiBUU_Output/"

for (( RunIndex=1; RunIndex<=Num_Runs; RunIndex++ )); do
    #Output_Dir="${GiBUU_Dir}/Output/${Base_Job_Card_Basename}_${RunIndex}"
    Effective_RunIndex=$((RunIndex + Offset)) # Add in the offset
    # Make the output directory as needed
    Output_Dir="/mnt/longship/projects/pet-hadron-2019/${USER}/GiBUU_Output/${Base_Job_Card_Basename}_${Effective_RunIndex}"
    mkdir -p "${Output_Dir}"
    cd "${Output_Dir}"
    sleep 1
    cp "${Base_Job_Card_ABS_Path}" "${Output_Dir}/${Base_Job_Card_Filename}"
    sleep 1
    Random_Seed="$(( ($(od -An -N4 -tu4 /dev/urandom | tr -d ' ') % 2147483647) + 1 ))" # Limit the random seed to something GiBUU can handle
    sed -i -E "s/^([[:space:]]*SEED=)[0-9]+/\1${Random_Seed}/" "${Output_Dir}/${Base_Job_Card_Filename}"
    # Make a log file
    # Define log filename using DD_MM_YYYY date format and run number
    Current_Date="$(date +%d_%m_%Y)"
    Log_File="${Output_Dir}/${Base_Job_Card_Basename}_Run_${Effective_RunIndex}_${Current_Date}.log"
    echo "Executed on: ${Current_Date}" > "${Log_File}"
    echo "" >> "${Log_File}"
    echo "" >> "${Log_File}"
    echo "SEED = ${Random_Seed}" >> "${Log_File}"
    echo "" >> "${Log_File}"
    echo "" >> "${Log_File}"
    "${GiBUU_Dir}/GiBUU.x" < "${Output_Dir}/${Base_Job_Card_Filename}" >> ${Log_File} 2>&1
    sleep 3
    Output_Filename="${Output_Dir}/Output_${Base_Job_Card_Basename}_${Effective_RunIndex}.root"
    if [ -f "${Output_Dir}/EventOutput.Pert.00000001.root" ]; then
        mv "${Output_Dir}/EventOutput.Pert.00000001.root" "$Output_Filename"
    else
        echo "Warning: '${Output_Dir}/EventOutput.Pert.00000001.root' not found after run $Effective_RunIndex." >&2
    fi
    # Return to starting directory for next iteration
    echo "Finished run: ${Effective_RunIndex}"
    sleep 1
done

echo ""
echo ""
echo "Finished all $Num_Runs runs!"

exit 0
