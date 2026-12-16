// vis-image-highlight.js
// Keep image-shaped nodes (the Driver octagons, shapes/octagon.svg) as images
// when the network's hover/click highlight greys them out.
//
// User feedback 2026-12-16 "Shapes inconsistency": hovering an element turned
// every other Driver from an octagon into a square. visNetwork 2.1.4
// (imageNodeAsHardToRead in htmlwidgets/visNetwork.js) swaps a greyed-out
// "image" node to shape "square"; Drivers are the only image nodes. Here a
// greyed-out image node keeps its shape and is drawn faded (node opacity), and
// the reset restores the opacity it had before (1, or e.g. 0.3 while the
// loop highlight in cld_interaction_helpers.R fades it). visNetwork still saves/hides the label and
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
        if (node.sesHiddenOpacity === undefined) node.sesHiddenOpacity = node.opacity === undefined ? 1 : node.opacity;
        node.shape = "image";
        node.opacity = SES_DIMMED_IMAGE_OPACITY;
      } else {
        if (node.options.sesHiddenOpacity === undefined) {
          node.setOptions({ sesHiddenOpacity: node.options.opacity === undefined ? 1 : node.options.opacity });
        }
        node.setOptions({ shape: "image", opacity: SES_DIMMED_IMAGE_OPACITY });
      }
    };
    patchedHard.sesPatched = true;

    // Restore the saved opacity only while the node still has the dimmed value.
    // If something set a new opacity while it was greyed (the loop highlight
    // writes 0.3 or 1), that newer value is kept.
    function restoredOpacity(current, saved) {
      if (current !== SES_DIMMED_IMAGE_OPACITY) return current === undefined ? 1 : current;
      return saved === undefined ? 1 : saved;
    }

    var patchedReset = function (node, imageType, type) {
      origReset.apply(this, arguments);
      if (type === "node") {
        node.opacity = restoredOpacity(node.opacity, node.sesHiddenOpacity);
        node.sesHiddenOpacity = undefined;
      } else {
        node.setOptions({ opacity: restoredOpacity(node.options.opacity, node.options.sesHiddenOpacity),
                          sesHiddenOpacity: undefined });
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
