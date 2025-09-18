#!/bin/bash

NETWORK_NAME="mongo-cluster"
if network_exists "$NETWORK_NAME"; then
  echo "Network $NETWORK_NAME already exists."
else
  echo "Creating network $NETWORK_NAME..."
  docker network create "$NETWORK_NAME"
fi

# Function to create a directory if it doesn't exist
create_directory() {
  if [ -d "$1" ]; then
    echo "Folder '$1' sudah ada."
  else
    sudo mkdir -p "$1"
    echo "Folder '$1' telah dibuat."
  fi
}

# List of directories to create
directories=(
  "/root/mongodb/data/mongo1_data"
  "/root/mongodb/data/mongo2_data"
  "/root/mongodb/data/mongo3_data"
  "/root/mongodb/data/mongo1_config"
  "/root/mongodb/data/mongo2_config"
  "/root/mongodb/data/mongo3_config"
)

# Loop through the list and create each directory if needed
for dir in "${directories[@]}"; do
  create_directory "$dir"
done

# Change ownership and permissions
sudo chown root:root -R /root/mongodb/data/
echo "Ownership is done."

sudo chmod -R 777 /root/mongodb/data/
echo "Permissions are set to 777."
