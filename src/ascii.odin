package ascii

import "core:os"
import "core:fmt"
import "core:bytes"
import "core:strconv"
import "core:image/png"
import img "core:image"

// TODO: Figure out resize parameters

TRANSLATION_TABLE := [?]u8 {
    ' ',
    '.',
    ':',
    '+',
    '=',
    '#',
    '@',

}


read_image :: proc(path : string) -> ^img.Image {

    image, err := img.load_from_file(path);
    if err != nil {
        
        fmt.println("Could not load image")
        return nil
    }
    return image

}


get_bytes_location :: proc(x : int, y : int, channels : int, depth : int, width : int, height : int) -> (int){
    if x < 0 || y < 0 do return -1
    pixel_size := channels * depth
    buffer_offset := y * width * pixel_size + x * pixel_size;
    return buffer_offset if buffer_offset < width * height * pixel_size else -1
}
// Expects pixel and size to be inside
get_pixel_mean :: proc(x , y , x_radius_left, x_radius_right , y_radius_top, y_radius_bot : int, image : ^img.Image) -> [dynamic]int{
    scaling := ( x_radius_left + x_radius_right + 1 ) * ( 1 + y_radius_top + y_radius_bot )
    bytes_per_channel := image.depth / 8
    buffer_bytes := bytes.buffer_to_bytes(&image.pixels)
    colors := make([dynamic]int, image.channels);
    for py : int = y - y_radius_top; py < y + y_radius_bot + 1; py += 1  {
        for px : int = x - x_radius_left; px < x + x_radius_right + 1; px +=1 {
            buffer_idx := get_bytes_location(px, py, image.channels, bytes_per_channel, image.width, image.height)
            pixel := buffer_bytes[buffer_idx:buffer_idx + image.channels * bytes_per_channel]
            for slice_i in 0..<image.channels{
                value : int;
                for i in 0..<bytes_per_channel {
                    value += int(pixel[slice_i * bytes_per_channel + i] << (8 * uint(i)))
                }
                colors[slice_i] += value / scaling
            }
        }
    }
    return colors;
}

determine_radius :: proc(new_width : int, new_height : int, image_width : int, image_height : int) -> (x_radius_left, x_radius_right , y_radius_top, y_radius_bot : int)
{
    x_pixels_p_pixel := image_width/new_width
    y_pixels_p_pixel := image_height/new_height
    x_radius_left = x_pixels_p_pixel / 2 - 1 + ( x_pixels_p_pixel % 2 )
    x_radius_right = x_pixels_p_pixel / 2
    y_radius_top = y_pixels_p_pixel / 2 - 1 + ( y_pixels_p_pixel % 2 )
    y_radius_bot = y_pixels_p_pixel / 2
    return 
}

image_to_ascii :: proc(x : int, y : int, image : ^img.Image) -> [dynamic]u8{
    
    ascii_image : [dynamic]u8
    x_l, x_r, y_t, y_b := determine_radius(x,y, image.width, image.height)
    bytes_per_channel := image.depth / 8
    channels := image.channels
    buffer_bytes := bytes.buffer_to_bytes(&image.pixels)

    i_start := y_t
    i_step := y_t + 1 + y_b
    i_end := image.height - y_b
    j_start := x_l
    j_step := x_l + 1 + x_r
    j_end := image.width - x_r


    defer delete(buffer_bytes)
    for i := i_start; i < i_end; i += i_step{
        for j := j_start; j < j_end; j += j_step{
            pixel := get_pixel_mean(j, i, x_l, x_r, y_t, y_b, image)
            defer delete(pixel)
            grayscale : int
            for slice_i in 0..<channels{
                grayscale += int(pixel[slice_i])
            }
            grayscale /= channels
            normalized := ( (255 - grayscale) * (len(TRANSLATION_TABLE) - 1) / ((1 << uint(8 * bytes_per_channel)) - 1))
            char := TRANSLATION_TABLE[normalized] 
            append(&ascii_image, char)
        }
    }
    return ascii_image
}


main :: proc(){
    x : int
    y : int
    image_path : string
    if len(os.args) == 3{
        x = strconv.parse_int(os.args[2]) or_else -1
    }
    else if len(os.args) == 4 {
        x = strconv.parse_int(os.args[2]) or_else -1
        y = strconv.parse_int(os.args[3]) or_else -1
    }
    
    if x == -1 || y == -1 || y < 0 || x < 0 do os.exit(-1)
    
    image_path = os.args[1]
    image := read_image(image_path)
    defer free(image)
    
    if x == 0 {
        x = image.width
        y = image.height
    }
    if y == 0 {
        y = image.height / (image.width / x)
    }

    ascii_image := image_to_ascii(x, y, image)
    defer delete(ascii_image)

    for i in 0..<y{
        fmt.println(string(ascii_image[x*i:x*(i+1)]))
    }


    return
}
