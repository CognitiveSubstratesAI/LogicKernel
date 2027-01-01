# ORIGINAL: what the C files of src/msw take from <windows.h>, <winreg.h> and <shlobj.h>: constants, structs and macros. The headers of
# src/msw itself (mscolour.h, msprocess.h, mswin.h) declare functions only. The file loads on every system: only a call needs Windows.
# allow-new-artifact: packages/xpce C port (Phase 1)
#
# Written, not verified on the system itself. The numbers, structs and functions are read from the public mingw-w64 headers
# (github.com/mingw-w64/mingw-w64 @ 977dd2f35754, mingw-w64-headers/include): the file and line stand beside each. The sizes and
# offsets of the structs are those of a 64-bit Windows, computed from the same text; test_mscolour.jl holds them.
# A HANDLE, HWND, HINSTANCE or HKEY is a `Ptr{Cvoid}`, a DWORD or UINT a `UInt32`, a BOOL a `Cint`, a wide text a `Cwchar_t` vector.

# ── <winuser.h>: GetSysColor() ──────────────────────────────────────────────────────────────────────────

const COLOR_SCROLLBAR = 0  # winuser.h:3812
const COLOR_BACKGROUND = 1  # winuser.h:3813
const COLOR_DESKTOP = COLOR_BACKGROUND  # winuser.h:3844
const COLOR_ACTIVECAPTION = 2  # winuser.h:3814
const COLOR_INACTIVECAPTION = 3  # winuser.h:3815
const COLOR_MENU = 4  # winuser.h:3816
const COLOR_WINDOW = 5  # winuser.h:3817
const COLOR_WINDOWFRAME = 6  # winuser.h:3818
const COLOR_MENUTEXT = 7  # winuser.h:3819
const COLOR_WINDOWTEXT = 8  # winuser.h:3820
const COLOR_CAPTIONTEXT = 9  # winuser.h:3821
const COLOR_ACTIVEBORDER = 10  # winuser.h:3822
const COLOR_INACTIVEBORDER = 11  # winuser.h:3823
const COLOR_APPWORKSPACE = 12  # winuser.h:3824
const COLOR_HIGHLIGHT = 13  # winuser.h:3825
const COLOR_HIGHLIGHTTEXT = 14  # winuser.h:3826
const COLOR_BTNFACE = 15  # winuser.h:3827
const COLOR_3DFACE = COLOR_BTNFACE  # winuser.h:3845
const COLOR_BTNSHADOW = 16  # winuser.h:3828
const COLOR_3DSHADOW = COLOR_BTNSHADOW  # winuser.h:3846
const COLOR_GRAYTEXT = 17  # winuser.h:3829
const COLOR_BTNTEXT = 18  # winuser.h:3830
const COLOR_INACTIVECAPTIONTEXT = 19  # winuser.h:3831
const COLOR_BTNHIGHLIGHT = 20  # winuser.h:3832
const COLOR_BTNHILIGHT = COLOR_BTNHIGHLIGHT  # winuser.h:3849
const COLOR_3DHIGHLIGHT = COLOR_BTNHIGHLIGHT  # winuser.h:3847
const COLOR_3DHILIGHT = COLOR_BTNHIGHLIGHT  # winuser.h:3848
const COLOR_3DDKSHADOW = 21  # winuser.h:3834
const COLOR_3DLIGHT = 22  # winuser.h:3835
const COLOR_INFOTEXT = 23  # winuser.h:3836
const COLOR_INFOBK = 24  # winuser.h:3837
const COLOR_HOTLIGHT = 26  # winuser.h:3838
const COLOR_GRADIENTACTIVECAPTION = 27  # winuser.h:3839
const COLOR_GRADIENTINACTIVECAPTION = 28  # winuser.h:3840
const COLOR_MENUHILIGHT = 29  # winuser.h:3841
const COLOR_MENUBAR = 30  # winuser.h:3842

# ── <wingdi.h> ──────────────────────────────────────────────────────────────────────────────────────────

"0x00BBGGRR"
const COLORREF = UInt32  # windef.h:61
# RGB(): wingdi.h:1400; GetRValue(), GetGValue(), GetBValue(): wingdi.h:1408
RGB(r::Integer, g::Integer, b::Integer)::COLORREF =
    (r & 0xff) % UInt32 | ((g & 0xff) % UInt32) << 8 | ((b & 0xff) % UInt32) << 16
GetRValue(rgb::COLORREF)::Int = Int(rgb & 0xff)
GetGValue(rgb::COLORREF)::Int = Int((rgb >> 8) & 0xff)
GetBValue(rgb::COLORREF)::Int = Int((rgb >> 16) & 0xff)

# ── <winuser.h>: metrics, contrast themes, windows ──────────────────────────────────────────────────────

const SM_CXHSCROLL = 21  # winuser.h:3094
const SM_CMOUSEBUTTONS = 43  # winuser.h:3116
const SPI_GETHIGHCONTRAST = 0x0042  # winuser.h:5109
const HCF_HIGHCONTRASTON = 0x00000001  # winuser.h:5557
const WM_SYSCOLORCHANGE = 0x0015  # winuser.h:1056
const WM_SETTINGCHANGE = 0x001a  # winuser.h:1059
const WS_EX_TOOLWINDOW = 0x00000080  # winuser.h:1615
const WS_POPUP = 0x80000000  # winuser.h:1581

struct HIGHCONTRASTW  # winuser.h:5543
    cbSize::UInt32
    dwFlags::UInt32
    lpszDefaultScheme::Ptr{Cwchar_t}
end
struct WNDCLASSW  # winuser.h:931
    style::UInt32
    lpfnWndProc::Ptr{Cvoid}
    cbClsExtra::Cint
    cbWndExtra::Cint
    hInstance::Ptr{Cvoid}
    hIcon::Ptr{Cvoid}
    hCursor::Ptr{Cvoid}
    hbrBackground::Ptr{Cvoid}
    lpszMenuName::Ptr{Cwchar_t}
    lpszClassName::Ptr{Cwchar_t}
end

# ── <winreg.h> ────────────────────────────────────────────────────────────────────────────

"`(HKEY)(LONG_PTR)(LONG)0x80000001`: the 32 bits with their sign"
const HKEY_CURRENT_USER = Ptr{Cvoid}((0x80000001 % Int32) % UInt)  # winreg.h:47
const RRF_RT_REG_DWORD = 0x00000010  # winreg.h:24

# ── <winbase.h>, <winnt.h>, <processthreadsapi.h>: processes and pipes ──────────────────────────────────

const INVALID_HANDLE_VALUE = Ptr{Cvoid}(typemax(UInt))  # handleapi.h:16
const DLL_PROCESS_ATTACH = 1  # winnt.h:9957
const DLL_THREAD_ATTACH = 2  # winnt.h:9958
const DLL_THREAD_DETACH = 3  # winnt.h:9959
const MAX_PATH = 260  # minwindef.h:33
const GENERIC_WRITE = 0x40000000  # winnt.h:3216
const OPEN_EXISTING = 3  # fileapi.h:20
const FILE_ATTRIBUTE_NORMAL = 0x00000080  # winnt.h:6226
const PIPE_ACCESS_INBOUND = 0x00000001  # winbase.h:164
const PIPE_TYPE_BYTE = 0x00000000  # winbase.h:175
const PIPE_WAIT = 0x00000000  # winbase.h:171
const FORMAT_MESSAGE_IGNORE_INSERTS = 0x00000200  # winbase.h:1208
const FORMAT_MESSAGE_FROM_SYSTEM = 0x00001000  # winbase.h:1211
const FILE_FLAG_OVERLAPPED = 0x40000000  # winbase.h:85
const HANDLE_FLAG_INHERIT = 0x00000001  # winbase.h:1112
const ERROR_FILE_NOT_FOUND = 2  # winerror.h:171
const ERROR_PATH_NOT_FOUND = 3  # winerror.h:172
const STARTF_USESTDHANDLES = 0x00000100  # winbase.h:1331
const DETACHED_PROCESS = 0x00000008  # winbase.h:417
const CREATE_NEW_PROCESS_GROUP = 0x00000200  # winbase.h:423
const CTRL_C_EVENT = 0  # consoleapi.h:108

struct SECURITY_ATTRIBUTES  # minwinbase.h:13
    nLength::UInt32
    lpSecurityDescriptor::Ptr{Cvoid}
    bInheritHandle::Cint
end
struct STARTUPINFOW  # processthreadsapi.h:72
    cb::UInt32
    lpReserved::Ptr{Cwchar_t}
    lpDesktop::Ptr{Cwchar_t}
    lpTitle::Ptr{Cwchar_t}
    dwX::UInt32
    dwY::UInt32
    dwXSize::UInt32
    dwYSize::UInt32
    dwXCountChars::UInt32
    dwYCountChars::UInt32
    dwFillAttribute::UInt32
    dwFlags::UInt32
    wShowWindow::UInt16
    cbReserved2::UInt16
    lpReserved2::Ptr{UInt8}
    hStdInput::Ptr{Cvoid}
    hStdOutput::Ptr{Cvoid}
    hStdError::Ptr{Cvoid}
end
"CreateProcessW() fills it in."
mutable struct PROCESS_INFORMATION  # processthreadsapi.h:96
    hProcess::Ptr{Cvoid}
    hThread::Ptr{Cvoid}
    dwProcessId::UInt32
    dwThreadId::UInt32
end
# handleapi.h:19
CloseHandle(h::Ptr{Cvoid})::Bool = (@ccall "kernel32".CloseHandle(h::Ptr{Cvoid})::Cint) != 0

# ── <shlobj.h> ──────────────────────────────────────────────────────────────────────────────────────────

const CSIDL_APPDATA = 0x001a  # shlobj.h:30
