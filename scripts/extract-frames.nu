#!/usr/bin/env nu

# extract_frames_interval.nu
# Extract frames from videos for YOLO training

def main [
    video_path?: string,         # Optional: video file or directory (absolute or relative)
    --interval: int,             # Extract every Nth frame
    --num-frames: int,           # Alternative: extract this many frames total
    --quality: int = 2,          # Quality (1-31, lower = better)
    --split: float = 0.8         # Train/val split ratio
] {
    
    # Check that exactly one extraction method is specified
    if $interval == null and $num_frames == null {
        print "Error: Must specify either --interval or --num-frames"
        return
    }
    
    if $interval != null and $num_frames != null {
        print "Error: Cannot specify both --interval and --num-frames"
        return
    }
    
    let dataset_dir = "yolo-project"
    
    # Create YOLO directory structure
    mkdir ($dataset_dir | path join "train" "images")
    mkdir ($dataset_dir | path join "train" "labels")
    mkdir ($dataset_dir | path join "val" "images")
    mkdir ($dataset_dir | path join "val" "labels")
    
    # Determine video source
    let videos = if $video_path == null {
        # Default: use videos/ folder
        let videos_dir = "videos"
        if not ($videos_dir | path exists) {
            print $"Error: Default videos/ folder not found"
            return
        }
        let all_files = (ls $videos_dir | where type == file | get name)
        $all_files | where {|f| ($f | str ends-with ".mp4") or ($f | str ends-with ".MP4") or ($f | str ends-with ".avi") or ($f | str ends-with ".AVI") or ($f | str ends-with ".mov") or ($f | str ends-with ".MOV")}
    } else {
        # Use provided path (absolute or relative)
        let path = ($video_path | path expand)
        
        if not ($path | path exists) {
            print $"Error: Path not found: ($path)"
            return
        }
        
        # Check if it's a file or directory
        let path_type = ($path | path type)
        
        if $path_type == "file" {
            # Single video file
            [$path]
        } else if $path_type == "dir" {
            # Directory of videos
            let all_files = (ls $path | where type == file | get name)
            $all_files | where {|f| ($f | str ends-with ".mp4") or ($f | str ends-with ".MP4") or ($f | str ends-with ".avi") or ($f | str ends-with ".AVI") or ($f | str ends-with ".mov") or ($f | str ends-with ".MOV")}
        } else {
            print $"Error: Invalid path type: ($path)"
            return
        }
    }
    
    let num_videos = ($videos | length)
    
    if $num_videos == 0 {
        print "No videos found"
        print "Supported formats: .mp4, .avi, .mov"
        return
    }
    
    print $"Found ($num_videos) video\(s\) to process"
    
    # Process each video
    for video in $videos {
        let video_name = ($video | path basename | path parse | get stem)
        let temp_dir = $"temp_frames_($video_name)"
        
        print $"Processing: ($video | path basename)"
        
        # Calculate interval if num-frames is specified
        let actual_interval = if $num_frames != null {
            # Get total frame count from video
            let total_frames = (ffprobe -v error -select_streams v:0 -count_packets -show_entries stream=nb_read_packets -of csv=p=0 $video | str trim | into int)
            let calculated = ($total_frames / $num_frames | math floor)
            
            if $calculated < 1 {
                print $"  Warning: Video only has ($total_frames) frames, extracting all"
                1
            } else {
                print $"  Video has ($total_frames) frames, extracting every ($calculated)th frame to get ~($num_frames) frames"
                $calculated
            }
        } else {
            print $"  Extracting every ($interval)th frame..."
            $interval
        }
        
        mkdir $temp_dir
        
        # Extract frames - ffmpeg will output sequentially numbered files
        ffmpeg -i $video -vf $"select='not\(mod\(n,($actual_interval)\)\)',setpts=N/FRAME_RATE/TB" -vsync 0 -q:v $quality $"($temp_dir)/frame_%06d.jpg" -loglevel quiet
        
        let extracted_frames = (ls $temp_dir | get name | sort)
        let total_frames_extracted = ($extracted_frames | length)
        
        if $total_frames_extracted == 0 {
            print $"  Warning: No frames extracted from ($video | path basename)"
            rm -rf $temp_dir
            continue
        }
        
        # Rename frames to include actual video frame numbers using enumerate
        let renamed_frames = ($extracted_frames | enumerate | each { |item|
            let frame_idx = $item.index
            let frame = $item.item
            let actual_frame_num = $frame_idx * $actual_interval
            let new_name = $"($video_name)_frame_($actual_frame_num | fill --alignment right --character '0' --width 6).jpg"
            let new_path = ($temp_dir | path join $new_name)
            mv $frame $new_path
            $new_path
        })
        
        # Shuffle for train/val split
        let shuffled_frames = ($renamed_frames | shuffle)
        
        # Split into train/val
        let train_count = ($total_frames_extracted * $split | math floor)
        let train_frames = ($shuffled_frames | first $train_count)
        let val_frames = ($shuffled_frames | skip $train_count)
        
        let num_train = ($train_frames | length)
        let num_val = ($val_frames | length)
        
        # Move frames to appropriate directories
        let train_images_dir = ($dataset_dir | path join "train" "images")
        let val_images_dir = ($dataset_dir | path join "val" "images")
        
        for frame in $train_frames {
            let frame_name = ($frame | path basename)
            let dest = ($train_images_dir | path join $frame_name)
            
            # Skip if already exists (duplicate frame number)
            if not ($dest | path exists) {
                mv $frame $dest
            } else {
                print $"  Skipping duplicate: ($frame_name)"
                rm $frame
            }
        }
        
        for frame in $val_frames {
            let frame_name = ($frame | path basename)
            let dest = ($val_images_dir | path join $frame_name)
            
            # Skip if already exists (duplicate frame number)
            if not ($dest | path exists) {
                mv $frame $dest
            } else {
                print $"  Skipping duplicate: ($frame_name)"
                rm $frame
            }
        }
        
        # Clean up temp directory
        rm -rf $temp_dir
        
        print $"  ✓ Extracted ($total_frames_extracted) frames \(train: ($num_train), val: ($num_val)\)"
    }
    
    # Create data.yaml
    let yaml_content = $"path: ($dataset_dir | path expand)
train: train/images
val: val/images

nc: 1
names: ['spider']
"
    
    $yaml_content | save -f ($dataset_dir | path join "data.yaml")
    
    print ""
    print $"✓ All frames extracted to ($dataset_dir)/"
    print $"✓ Created data.yaml"
    print ""
    print "Next steps:"
    print $"1. Annotate images in ($dataset_dir)/train/images/ and ($dataset_dir)/val/images/"
    print "2. Place corresponding .txt label files in the labels/ folders"
    print "3. Train your model!"
}