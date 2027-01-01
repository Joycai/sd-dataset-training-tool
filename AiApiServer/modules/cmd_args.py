import argparse


def build_parser(**kwargs):
    """Share the server's option definitions with offline documentation checks."""
    parser = argparse.ArgumentParser(**kwargs)

    parser.add_argument(
        "--device-id", type=int, help="CUDA Device ID to use interrogators", default=None
    )
    parser.add_argument(
        "--host",
        type=str,
        help="Host interface to bind the HTTP server to (default: 127.0.0.1)",
        default="127.0.0.1",
    )
    parser.add_argument(
        "--port",
        type=int,
        help="Port to bind the HTTP server to (default: 50051)",
        default=50051,
    )
    parser.add_argument(
        "--allow-video-dir",
        type=str,
        help="Directory allowlist required for VIDEO_PATH requests",
        default=None,
    )
    parser.add_argument(
        "--force-install-torch",
        choices=['cu117', 'cu118', 'cu120', 'cpu'],
        help="Force install the latest PyTorch with specified compute platform (if not installed in this computer)",
        default=None,
    )

    return parser


def get_args():
    opts, _ = build_parser().parse_known_args()
    return opts

