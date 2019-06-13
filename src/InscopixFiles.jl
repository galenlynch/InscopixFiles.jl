module InscopixFiles

using Dates: DateTime, @dateformat_str, hour, Hour
using GLUtilities: PreciseDateTime
using LightXML: find_element,
    get_elements_by_tagname,
    attribute,
    content,
    parse_file,
    root

export
    INSCOPIX_XML_REG,
    InscopixMetadata,
    VideoFile

const INSCOPIX_DATETIME_REG = r"(.*\.\d{3})(\d{3})\s*(AM|PM)?$"i
const INSCOPIX_DF = dateformat"u d, y H:M:S.s"
const INSCOPIX_XML_REG = r"recording_(\d{8})_(\d{6}).xml"
const INSCOPIX_VIDEO_TIME_REG = r"(\d{2}):(\d{2})"

function parse_attr(f, attrs, name)
    el = find_attr_element_by_name(attrs, name)
    f(content(el))
end

parse_attr(::Type{T}, attrs, name) where T =
    parse_attr(x -> parse(T, x), attrs, name)

find_attr_element_by_name(attrs, s) =
    filter(x -> attribute(x, "name") == s, attrs)[1]

function inscopix_datetime(s)
    m = match(INSCOPIX_DATETIME_REG, s)
    ampm = uppercase(something(m.captures[3], ""))
    d = DateTime(m.captures[1], INSCOPIX_DF)
    d_adj = d + Hour(12 * +(ampm == "PM", ampm == "" || hour(d) != 12, -1))
    PreciseDateTime(d_adj, parse(Int, m[2]))
end

function parse_int_arr(s)
    isempty(s) && throw(ArgumentError("$s is not a vector"))
    first_ind = firstindex(s)
    last_ind = lastindex(s)
    s[first_ind] == '[' && s[last_ind] == ']' ||
        throw(ArgumentError("$s is not a vector"))
    subs = SubString(s, nextind(s, first_ind), prevind(s, last_ind))
    Int[parse(Int, m.match) for m in eachmatch(r"[0-9]+", subs)]
end

function parse_inscopix_dur(s)
    m = match(INSCOPIX_VIDEO_TIME_REG, s)
    m == nothing && error("no match")
    60 * parse(Int, m[1]) + parse(Int, m[2])
end

function parse_file_node(filenode)
    fstr = content(filenode)
    nframe = parse(Int, attribute(filenode, "frames"))
    return fstr, nframe
end

struct VideoFile
    name::String
    nframes::Int
end

VideoFile(filenode) = VideoFile(parse_file_node(filenode)...)

struct InscopixMetadata
    width::Int
    height::Int
    fps::Float32
    exposure::Float32
    duration::Float32 # seconds
    nframes::Int
    ndropped::Int
    dropped_frames::Vector{Int}
    gain::Float32
    ledpower::Int
    recording_start::PreciseDateTime
    recording_stop::PreciseDateTime
    hardware_serial::String
    rawfile::VideoFile
    decompressed::Vector{VideoFile}
end

function InscopixMetadata(xd)
    xr = root(xd)

    attrs_el = find_element(xr, "attrs")
    attrs = get_elements_by_tagname(attrs_el, "attr")

    width           = parse_attr(Int,                attrs, "width")
    height          = parse_attr(Int,                attrs, "height")
    fps             = parse_attr(Float32,            attrs, "fps")
    exposure        = parse_attr(Float32,            attrs, "exposure")
    duration        = parse_attr(parse_inscopix_dur, attrs, "time")
    nframes         = parse_attr(Int,                attrs, "frames")
    ndropped        = parse_attr(Int,                attrs, "dropped_count")
    dropped_frames  = parse_attr(parse_int_arr,      attrs, "dropped")
    gain            = parse_attr(Float32,            attrs, "gain")
    ledpower        = parse_attr(Int,                attrs, "led_power")
    recording_start = parse_attr(inscopix_datetime,  attrs, "record_start")
    recording_stop  = parse_attr(inscopix_datetime,  attrs, "record_end")
    hardware_serial = parse_attr(string,             attrs, "hardware_serial_number")

    raw_filenode = find_element(xr, "file")
    raw_finfo = VideoFile(raw_filenode)

    dec_node= find_element(xr, "decompressed")
    if dec_node == nothing
        dec_finfos = VideoFile[]
    else
        dec_filenodes = get_elements_by_tagname(dec_node, "file")
        dec_finfos = map(VideoFile, dec_filenodes)
    end

    InscopixMetadata(
        width,
        height,
        fps,
        exposure,
        duration,
        nframes,
        ndropped,
        dropped_frames,
        gain,
        ledpower,
        recording_start,
        recording_stop,
        hardware_serial,
        raw_finfo,
        dec_finfos
    )
end

InscopixMetadata(fname::AbstractString) = InscopixMetadata(parse_file(fname))

function check_for_missing_decompressed_files(searchdir, dir_listing)
    missing_tiffs = similar(dir_listing)
    nmissing = 0
    for xml in filter(x -> occursin(INSCOPIX_XML_REG, x), dir_listing)
        metad = InscopixMetadata(joinpath(searchdir, xml))
        dec_names = map(x -> x.name, metad.decompressed)
        found_tiffs = indexin(dec_names, dir_listing)
        n_this_missing = count(isnothing, found_tiffs)
        missing_tiffs[nmissing + 1:nmissing + n_this_missing] =
            dec_names[found_tiffs .== nothing]
        nmissing += n_this_missing
    end
    resize!(missing_tiffs, nmissing)
    missing_tiffs
end

check_for_missing_decompressed_files(searchdir::AbstractString) =
    check_for_missing_decompressed_files(searchdir, readdir(searchdir))

end # module
