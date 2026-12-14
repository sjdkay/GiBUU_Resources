#!/bin/bash

# Validate number input arguments
if [ "$#" -ne 3 ]; then
    echo "Usage: Process_GiBUU_Viking.sh <job_card_path> <num_runs> <num_runs_per_node>" >&2
    exit 1
fi

Base_Job_Card_Path="$1"
Num_Runs="$2"
Runs_pNode="$3"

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

# Ensure Runs_pNode is a positive integer
if ! [[ "$Runs_pNode" =~ ^[1-9][0-9]*$ ]]; then
    echo "Error: Number of runs per node must be a positive integer." >&2
    exit 1
fi

if [ "$Runs_pNode" -gt 100 ]; then
    Runs_pNode=100
    echo "!!! Notice !!! Runs per node set to a default maximum of 100. !!! Notice !!!"
fi
# If runs per node specified is greater than the number of runs, set them to be equal
if [ "$Runs_pNode" -gt "$Num_Runs" ]; then
    Runs_pNode="$Num_Runs"
fi

# Calculate total number of jobs to submit
Num_Jobs=$(( (Num_Runs + Runs_pNode - 1) / Runs_pNode ))

# Get absolute path and filename of provided job card
Base_Job_Card_ABS_Path="$(realpath "$Base_Job_Card_Path")"
Base_Job_Card_Filename="$(basename "$Base_Job_Card_ABS_Path")"
Base_Job_Card_Basename="${Base_Job_Card_Filename%.job}" # Strip .job from end of filename

# Directory to store generated Slurm submission scripts and Slurm logs
Slurm_Script_Dir="/mnt/scratch/projects/pet-hadron-2019/${USER}/GiBUU_Output/Slurm_Job_Cards"
mkdir -p "${Slurm_Script_Dir}"
Current_Date="$(date +%d_%m_%Y)"

for ((Job_Idx=0; Job_Idx<Num_Jobs; Job_Idx++)); do
    Offset=$(( Job_Idx * Runs_pNode ))
    # Calculate runs for this job, this ensures we deal with any remaining runs on the final job
    Remaining_Runs=$(( Num_Runs - Offset ))
    if [ "$Remaining_Runs" -lt "$Runs_pNode" ]; then
        Job_Runs="$Remaining_Runs"
    else
        Job_Runs="$Runs_pNode"
    fi
    Start_Run=$(( Offset + 1 ))
    End_Run=$(( Offset + Job_Runs ))
    Job_Name="GiBUU_${Base_Job_Card_Basename}_${Current_Date}_Runs_${Start_Run}_${End_Run}"
    Job_Script="${Slurm_Script_Dir}/${Job_Name}.slurm"

    cat << EOF > "${Job_Script}"
#!/bin/bash
#SBATCH --job-name=${Job_Name}
#SBATCH --account=pet-hadron-2019        # Project account to use
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --time=24:00:00
#SBATCH --output=${Slurm_Script_Dir}/${Job_Name}_%j.out
#SBATCH --error=${Slurm_Script_Dir}/${Job_Name}_%j.err

# Ensure module command and USER variable are initialized on compute nodes
source /etc/profile
export USER="\$(whoami)"

# purge any existing modules
module purge

# Load modules
module load ROOT/6.32.20-foss-2023b

# Abort if any command fails
set -e

# Run the worker script with the 3 arguments: <job_card> <num_runs> <offset>
/mnt/longship/projects/pet-hadron-2019/RunGiBUU_Viking.sh "${Base_Job_Card_ABS_Path}" "${Job_Runs}" "${Offset}"
EOF

    sbatch "${Job_Script}"
    echo "Submitted job $((Job_Idx + 1))/${Num_Jobs}"
done

echo "Submitted all jobs. Script finished :)"

exit 0
