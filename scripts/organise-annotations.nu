#!/usr/bin/env nu

# organize_annotations.nu
# Move Label Studio YOLO export into spider_dataset structure

def main [
    export_dir: string,  # Path to Label Studio export (e.g., project-6-at-2025-11-05...)
] {
    
    let dataset_dir = "spider_dataset"
    let labels_dir = ($export_dir | path join "labels")
    
    # Check if export directory exists
    if not ($export_dir | path exists) {
        print $"Error: Export directory not found: ($export_dir)"
        return
    }
    
    if not ($labels_dir | path exists) {
        print $"Error: No labels directory found in ($export_dir)"
        return
    }
    
    # Get all label files
    let label_files = (ls $labels_dir | where type == file | get name)
    let num_labels = ($label_files | length)
    
    if $num_labels == 0 {
        print "No label files found in export"
        return
    }
    
    print $"Found ($num_labels) annotation files"
    
    # For each label file, find the corresponding image and move to correct location
    for label_file in $label_files {
        let label_name = ($label_file | path basename)
        
        # Strip Label Studio's random prefix (format: XXXXXXXX-filename.txt)
        # Look for pattern: 8 hex chars followed by dash
        let clean_name = ($label_name | str replace --regex '^[0-9a-f]{8}-' '')
        let image_name = ($clean_name | str replace ".txt" ".jpg")
        
        print $"Processing: ($label_name) -> looking for ($image_name)"
        
        # Check if image exists in train or val
        let train_img = ($dataset_dir | path join "train" "images" $image_name)
        let val_img = ($dataset_dir | path join "val" "images" $image_name)
        
        if ($train_img | path exists) {
            # Copy label to train with clean name
            let dest = ($dataset_dir | path join "train" "labels" $clean_name)
            cp $label_file $dest
            print $"✓ Copied to train/labels/($clean_name)"
        } else if ($val_img | path exists) {
            # Copy label to val with clean name
            let dest = ($dataset_dir | path join "val" "labels" $clean_name)
            cp $label_file $dest
            print $"✓ Copied to val/labels/($clean_name)"
        } else {
            print $"⚠ Warning: No matching image found for ($image_name)"
            print $"  Checked: ($train_img)"
            print $"  Checked: ($val_img)"
        }
    }
    
    print ""
    print "✓ Annotations organized!"
    print ""
    print "Current dataset status:"
    
    # Show counts
    let train_images = (ls ($dataset_dir | path join "train" "images") | length)
    let train_labels = (ls ($dataset_dir | path join "train" "labels") | length)
    let val_images = (ls ($dataset_dir | path join "val" "images") | length)
    let val_labels = (ls ($dataset_dir | path join "val" "labels") | length)
    
    print $"  Train: ($train_labels)/($train_images) images annotated"
    print $"  Val:   ($val_labels)/($val_images) images annotated"
    
    let total_annotated = ($train_labels + $val_labels)
    let total_images = ($train_images + $val_images)
    
    if $total_annotated < $total_images {
        let remaining = ($total_images - $total_annotated)
        print ""
        print $"⚠ You still have ($remaining) unannotated images"
        print "Continue annotating in Label Studio, then run this script again"
    } else {
        print ""
        print "🎉 All images are annotated! Ready to train!"
    }
}