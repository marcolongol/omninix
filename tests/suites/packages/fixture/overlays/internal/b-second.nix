_final: prev: {
  omninixOrder = prev.omninixOrder ++ ["b"];
  hello-fixture = prev.hello-fixture // {overridden = true;};
}
