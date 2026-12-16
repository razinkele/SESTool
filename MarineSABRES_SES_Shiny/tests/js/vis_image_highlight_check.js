// Node check for www/vis-image-highlight.js against visNetwork's real highlight code.
// Usage: node vis_image_highlight_check.js <path to visNetwork.js> <path to vis-image-highlight.js>
// Prints one JSON line with what happened to an image node and a plain node.
"use strict";
const fs = require("fs");
const vm = require("vm");
const [visPath, fixPath] = process.argv.slice(2);

const ctx = { HTMLWidgets: { shinyMode: false, widget: function () {} }, console: console };
ctx.window = ctx;
vm.createContext(ctx);
vm.runInContext(fs.readFileSync(visPath, "utf8"), ctx, { filename: "visNetwork.js" });

function run() {
  const network = { body: { nodes: {
    1: { options: { color: "#776db3" } }, 2: { options: { color: "#5abc67" } } } } };
  const options = { nodes: {}, groups: undefined };
  const driver = { id: 1, shape: "image", image: "shapes/octagon.svg", label: "Driver", color: "#776db3" };
  const activity = { id: 2, shape: "hexagon", label: "Activity", color: "#5abc67" };
  ctx.nodeAsHardToRead(driver, options, "rgba(200,200,200,0.5)", "rgba(200,200,200,1)", network, "node");
  ctx.nodeAsHardToRead(activity, options, "rgba(200,200,200,0.5)", "rgba(200,200,200,1)", network, "node");
  const dimmed = { driver_shape: driver.shape, driver_opacity: driver.opacity, driver_label: driver.label,
                   activity_shape: activity.shape, activity_color: activity.color };
  ctx.resetOneNode(driver, options, network);
  ctx.resetOneNode(activity, options, network);
  // a driver already faded by the loop highlight keeps that fade after the hover reset
  const faded = { id: 1, shape: "image", image: "shapes/octagon.svg", label: "Faded", color: "#776db3", opacity: 0.3 };
  ctx.nodeAsHardToRead(faded, options, "rgba(200,200,200,0.5)", "rgba(200,200,200,1)", network, "node");
  ctx.resetOneNode(faded, options, network);
  // a loop selected while the driver is greyed (it sets opacity 0.3 on the node)
  // keeps that newer fade when the click highlight is cleared
  const late = { id: 1, shape: "image", image: "shapes/octagon.svg", label: "Late", color: "#776db3" };
  ctx.nodeAsHardToRead(late, options, "rgba(200,200,200,0.5)", "rgba(200,200,200,1)", network, "node");
  late.opacity = 0.3;
  ctx.resetOneNode(late, options, network);
  return { dimmed: dimmed, faded_after_reset: faded.opacity, loop_after_dim_reset: late.opacity,
           reset: { driver_shape: driver.shape, driver_opacity: driver.opacity, driver_label: driver.label,
                    activity_shape: activity.shape, activity_label: activity.label } };
}

const before = run();
vm.runInContext(fs.readFileSync(fixPath, "utf8"), ctx, { filename: "vis-image-highlight.js" });
const after = run();
console.log(JSON.stringify({ before: before, after: after }));
