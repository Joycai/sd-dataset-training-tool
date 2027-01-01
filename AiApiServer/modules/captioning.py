# pylint: disable=bad-indentation

from .interrogator import Interrogator
from .interrogators import BLIPLargeCaptioning, BLIP2Captioning, GITLargeCaptioning, Florence2Captioning, \
    Moondream2Captioning, JoyCaptionCaptioning, Qwen25CaptionCaptioning, KeyeCaptionCaptioning


def _request_split(params: dict, default: bool) -> bool:
    # Registered instances also supply /getmodelparams. Never change their defaults.
    return params["split"] == "true" if "split" in params else default


class Captioning(Interrogator):
    def start(self, net_params: dict, skip_online: bool = False):
        pass

    def stop(self):
        pass

    def predict(self, data_obj, data_type):
        raise NotImplementedError()

    def name(self):
        raise NotImplementedError()

    def mode_type(self):
        raise NotImplementedError()


class BLIP(Captioning):
    def __init__(self, intType):
        self.interrogator = BLIPLargeCaptioning()
        self.type = intType
        self.video_supported = False
        self.repo_name = ""

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(skip_online=skip_online)

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        tags = self.interrogator.apply(data_obj, data_type)[0].split(",")
        return [t for t in tags if t]

    def name(self):
        return "BLIP"

    def mode_type(self):
        return self.type


class BLIP2(Captioning):
    def __init__(self, repo_name, intType):
        self.interrogator = BLIP2Captioning(repo_name)
        self.repo_name = repo_name
        self.type = intType
        self.video_supported = False

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(skip_online=skip_online)

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        tags = self.interrogator.apply(data_obj, data_type)[0].split(",")
        return [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type


class GITLarge(Captioning):
    def __init__(self, intType):
        self.interrogator = GITLargeCaptioning()
        self.type = intType
        self.video_supported = False
        self.repo_name = ""

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(skip_online=skip_online)

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        tags = self.interrogator.apply(data_obj, data_type)[0].split(",")
        return [t for t in tags if t]

    def name(self):
        return "GIT-large-COCO"

    def mode_type(self):
        return self.type


class Florence2(Captioning):
    def __init__(self, repo_name, commandsList, defPrompt, needSplit, intType):
        self.interrogator = Florence2Captioning(repo_name)
        self.repo_name = repo_name
        self.commands = commandsList
        self.defaultCommand = commandsList[0]
        self.defaultPrompt = defPrompt
        self.split = needSplit
        self.type = intType
        self.video_supported = False

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(
            net_params.get("cmd", self.defaultCommand),
            net_params.get("prompt", self.defaultPrompt),
            _request_split(net_params, self.split),
            skip_online=skip_online,
        )

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        res = self.interrogator.apply(data_obj, data_type)
        # tags = res[0].split(",")
        return res  # [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type


class Moondream2(Captioning):
    def __init__(self, repo_name, commandsList, defPrompt, needSplit, intType):
        self.interrogator = Moondream2Captioning(repo_name)
        self.repo_name = repo_name
        self.commands = commandsList
        self.defaultCommand = commandsList[0]
        self.defaultPrompt = defPrompt
        self.split = needSplit
        self.type = intType
        self.video_supported = False

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(
            net_params.get("cmd", self.defaultCommand),
            net_params.get("query", self.defaultPrompt),
            _request_split(net_params, self.split),
            skip_online=skip_online,
        )

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        res = self.interrogator.apply(data_obj, data_type)
        # tags = res[0].split(",")
        return res  # [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type


class JoyCaption(Captioning):
    def __init__(self, repo_name, defPrompt, needSplit, intType):
        self.interrogator = JoyCaptionCaptioning(repo_name)
        self.repo_name = repo_name
        # self.commands = commandsList
        # self.defaultCommand = commandsList[0]
        self.defaultPrompt = defPrompt
        self.split = needSplit
        self.type = intType
        self.video_supported = False

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(
            net_params.get("query", self.defaultPrompt),
            _request_split(net_params, self.split),
            skip_online=skip_online,
        )

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        res = self.interrogator.apply(data_obj, data_type)
        # tags = res[0].split(",")
        return res  # [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type


class Qwen25Caption(Captioning):
    def __init__(self, repo_name, defPrompt, needSplit, video_supported, intType):
        self.interrogator = Qwen25CaptionCaptioning(repo_name)
        self.repo_name = repo_name
        # self.commands = commandsList
        # self.defaultCommand = commandsList[0]
        self.defaultPrompt = defPrompt
        self.split = needSplit
        self.type = intType
        self.video_supported = video_supported
        self.fps = 1
        self.max_frames = -1
        self.min_pixels = -1
        self.max_pixels = -1

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(
            net_params.get("query", self.defaultPrompt),
            _request_split(net_params, self.split),
            net_params.get("fps", self.fps),
            net_params.get("max_frames", self.max_frames),
            net_params.get("min_pixels", self.min_pixels),
            net_params.get("max_pixels", self.max_pixels),
            skip_online=skip_online,
        )

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        res = self.interrogator.apply(data_obj, data_type)
        # tags = res[0].split(",")
        return res  # [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type

class KeyeCaption(Captioning):
    def __init__(self, repo_name, defPrompt, needSplit, video_supported, intType):
        self.interrogator = KeyeCaptionCaptioning(repo_name)
        self.repo_name = repo_name
        # self.commands = commandsList
        # self.defaultCommand = commandsList[0]
        self.defaultPrompt = defPrompt
        self.split = needSplit
        self.type = intType
        self.video_supported = video_supported
        self.fps = 1
        self.max_frames = -1
        self.min_pixels = -1
        self.max_pixels = -1

    def start(self, net_params: dict, skip_online: bool = False):
        self.interrogator.load(
            net_params.get("query", self.defaultPrompt),
            _request_split(net_params, self.split),
            net_params.get("fps", self.fps),
            net_params.get("max_frames", self.max_frames),
            net_params.get("min_pixels", self.min_pixels),
            net_params.get("max_pixels", self.max_pixels),
            skip_online=skip_online,
        )

    def stop(self):
        self.interrogator.unload()

    def predict(self, data_obj, data_type):
        res = self.interrogator.apply(data_obj, data_type)
        # tags = res[0].split(",")
        return res  # [t for t in tags if t]

    def name(self):
        return self.repo_name

    def mode_type(self):
        return self.type
