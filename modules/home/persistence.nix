{lib, ...}: {
  options.omninix.persistence = {
    directories = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      example = [".ssh" "Documents"];
      description = "Folders in the home to keep under /persist/home/<user>, when the host persists.";
    };
    files = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [];
      description = "Files in the home to keep under /persist/home/<user>, when the host persists.";
    };
  };
}
