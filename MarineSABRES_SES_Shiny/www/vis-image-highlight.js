// vis-image-highlight.js
// Keep image-shaped nodes (the Driver octagons, shapes/octagon.svg) as images
// when the network's hover/click highlight greys them out.
//
// User feedback 2026-12-16 "Shapes inconsistency": hovering an element turned
// every other Driver from an octagon into a square. visNetwork 2.1.4
// (imageNodeAsHardToRead in htmlwidgets/visNetwork.js) swaps a greyed-out
// "image" node to shape "square"; Drivers are the only image nodes. Here a
// greyed-out image node keeps its shape and is drawn faded (node opacity), and
// the reset restores full opacity. visNetwork still saves/hides the label and
// colour and sets hiddenImage, so its own reset path is unchanged.
//
// visNetwork declares these as global functions and calls them by name, so
// replacing the globals is enough. Its script may load after this one (widget
// dependencies arrive with the first network), so install() runs again on
// every shiny:idle and is a no-op once patched.
(function (root) {
  "use strict";

  var SES_DIMMED_IMAGE_OPACITY = 0.25;

  function install() {
    var origHard = root.imageNodeAsHardToRead;
    var origReset = root.simpleImageResetNode;
    if (typeof origHard !== "function" || typeof origReset !== "function") return false;
    if (origHard.sesPatched) return true;

    var patchedHard = function (node, imageType, hideColor1, hideColor2, type) {
      origHard.apply(this, arguments);
      if (imageType !== "image") return;          // circularImage: unchanged
      if (type === "node") {
        node.shape = "image";
        node.opacity = SES_DIMMED_IMAGE_OPACITY;
      } else {
        node.setOptions({ shape: "image", opacity: SES_DIMMED_IMAGE_OPACITY });
      }
    };
    patchedHard.sesPatched = true;

    var patchedReset = function (node, imageType, type) {
      origReset.apply(this, arguments);
      if (type === "node") {
        node.opacity = 1;
      } else {
        node.setOptions({ opacity: 1 });
      }
    };

    root.imageNodeAsHardToRead = patchedHard;
    root.simpleImageResetNode = patchedReset;
    return true;
  }

  root.sesInstallImageHighlightFix = install;
  install();
  if (root.jQuery && root.document) {
    root.jQuery(root.document).on("shiny:idle shiny:value", install);
    root.jQuery(install);
  }
})(typeof window !== "undefined" ? window : this);
